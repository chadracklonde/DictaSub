package dev.dictasub.dictasub.onde

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs

/**
 * Extraction des crêtes audio d'une vidéo locale (chemin ou URI content://)
 * avec MediaExtractor + MediaCodec, sans dépendance externe ni FFmpeg.
 *
 * NON VÉRIFIÉ SUR APPAREIL : écrit sans pouvoir compiler ni exécuter ici (ni
 * SDK Android ni appareil). À essayer selon le protocole de docs/forme-onde.md.
 *
 * Contrat avec le côté Dart (lib/onde/extracteur_android.dart) :
 * - EventChannel [CANAL], arguments : source (String), fenetreMs (Int),
 *   depuisFenetre (Int).
 * - Chaque événement est un ByteArray : des crêtes linéaires (0 à 32768) en
 *   uint16 petit-boutiste, une par fenêtre, consécutives à partir de
 *   [depuisFenetre]. À la fin du flux : endOfStream. En cas d'échec : error.
 * - Annuler l'écoute (onCancel) arrête le décodage et libère le décodeur.
 * - Aucune mémoire proportionnelle à la durée : on ne garde qu'un paquet de
 *   [FENETRES_PAR_PAQUET] crêtes.
 */
class OndeAndroid(private val contexte: Context) : EventChannel.StreamHandler {

    companion object {
        const val CANAL = "dev.dictasub/onde"
        private const val FENETRES_PAR_PAQUET = 250
        private const val DELAI_US = 10_000L

        fun enregistrer(contexte: Context, messager: BinaryMessenger) {
            EventChannel(messager, CANAL).setStreamHandler(OndeAndroid(contexte))
        }
    }

    private val principal = Handler(Looper.getMainLooper())

    @Volatile
    private var annule = false
    private var fil: Thread? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val args = arguments as Map<*, *>
        val source = args["source"] as String
        val fenetreMs = (args["fenetreMs"] as Number).toInt()
        val depuis = (args["depuisFenetre"] as Number).toInt()
        annule = false
        fil = Thread({
            try {
                decoder(source, fenetreMs, depuis) { octets ->
                    principal.post { if (!annule) events.success(octets) }
                }
                principal.post { if (!annule) events.endOfStream() }
            } catch (e: Throwable) {
                principal.post {
                    if (!annule) events.error("ONDE", e.message ?: e.toString(), null)
                }
            }
        }, "dictasub-onde").also { it.start() }
    }

    override fun onCancel(arguments: Any?) {
        annule = true
        fil = null
    }

    private fun decoder(
        source: String,
        fenetreMs: Int,
        depuisFenetre: Int,
        envoyer: (ByteArray) -> Unit,
    ) {
        val extracteur = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            if (source.startsWith("content://") || source.startsWith("file://")) {
                extracteur.setDataSource(contexte, Uri.parse(source), null)
            } else {
                extracteur.setDataSource(source)
            }
            var piste = -1
            var format: MediaFormat? = null
            for (i in 0 until extracteur.trackCount) {
                val f = extracteur.getTrackFormat(i)
                if ((f.getString(MediaFormat.KEY_MIME) ?: "").startsWith("audio/")) {
                    piste = i
                    format = f
                    break
                }
            }
            if (piste < 0 || format == null) throw IllegalStateException("Aucune piste audio")
            extracteur.selectTrack(piste)
            val debutUs = depuisFenetre.toLong() * fenetreMs * 1000L
            if (debutUs > 0) extracteur.seekTo(debutUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            val mime = format.getString(MediaFormat.KEY_MIME)!!
            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            var frequence = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            var canaux = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            var flottant = false

            val paquet = ByteBuffer.allocate(FENETRES_PAR_PAQUET * 2).order(ByteOrder.LITTLE_ENDIAN)
            // Fenêtre en cours d'accumulation (indice absolu) et sa crête.
            var fenetre = depuisFenetre.toLong()
            var crete = 0
            // Indice d'échantillon courant (dans le flux, depuis 0).
            var echantillon = 0L
            var premier = true

            fun sortirCrete(c: Int) {
                paquet.putShort(c.coerceIn(0, 65535).toShort())
                if (!paquet.hasRemaining()) {
                    envoyer(paquet.array().copyOf())
                    paquet.clear()
                }
            }

            val info = MediaCodec.BufferInfo()
            var finEntree = false
            var fini = false
            while (!fini && !annule) {
                if (!finEntree) {
                    val i = codec.dequeueInputBuffer(DELAI_US)
                    if (i >= 0) {
                        val tampon = codec.getInputBuffer(i)!!
                        val n = extracteur.readSampleData(tampon, 0)
                        if (n < 0) {
                            codec.queueInputBuffer(i, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            finEntree = true
                        } else {
                            codec.queueInputBuffer(i, 0, n, extracteur.sampleTime, 0)
                            extracteur.advance()
                        }
                    }
                }
                val o = codec.dequeueOutputBuffer(info, DELAI_US)
                when {
                    o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val nf = codec.outputFormat
                        frequence = nf.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        canaux = nf.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        flottant = nf.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            nf.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                    }
                    o >= 0 -> {
                        if (info.size > 0) {
                            val tampon = codec.getOutputBuffer(o)!!
                            tampon.position(info.offset)
                            tampon.limit(info.offset + info.size)
                            tampon.order(ByteOrder.nativeOrder())
                            val octetsParEchantillon = if (flottant) 4 else 2
                            val trames = info.size / (octetsParEchantillon * canaux)
                            // Recale sur l'horodatage du paquet au premier, ou
                            // après un saut de plus de 100 ms.
                            val attendu = info.presentationTimeUs * frequence / 1_000_000L
                            if (premier || abs(attendu - echantillon) > frequence / 10) {
                                echantillon = attendu
                                premier = false
                            }
                            for (t in 0 until trames) {
                                var m = 0
                                for (c in 0 until canaux) {
                                    val v = if (flottant) {
                                        (abs(tampon.getFloat()) * 32768f).toInt()
                                    } else {
                                        abs(tampon.getShort().toInt())
                                    }
                                    if (v > m) m = v
                                }
                                val w = echantillon * 1000L / (frequence.toLong() * fenetreMs)
                                echantillon++
                                if (w < fenetre) continue // avant le point de reprise
                                while (fenetre < w) { // fenêtre finie (ou trou : silence)
                                    sortirCrete(crete)
                                    crete = 0
                                    fenetre++
                                }
                                if (m > crete) crete = m
                            }
                        }
                        codec.releaseOutputBuffer(o, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) fini = true
                    }
                }
            }
            if (annule) return
            sortirCrete(crete) // dernière fenêtre, éventuellement incomplète
            if (paquet.position() > 0) envoyer(paquet.array().copyOf(paquet.position()))
        } finally {
            try { codec?.stop() } catch (_: Throwable) {}
            try { codec?.release() } catch (_: Throwable) {}
            extracteur.release()
        }
    }
}
