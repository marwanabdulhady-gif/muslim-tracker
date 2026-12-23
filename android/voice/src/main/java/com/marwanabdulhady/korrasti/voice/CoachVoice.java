package com.marwanabdulhady.korrasti.voice;

import ai.onnxruntime.OnnxTensor;
import ai.onnxruntime.OrtEnvironment;
import ai.onnxruntime.OrtSession;
import android.content.Context;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioTrack;
import android.os.Process;
import android.util.Log;
import com.chaquo.python.PyObject;
import com.chaquo.python.Python;
import com.chaquo.python.android.AndroidPlatform;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/**
 * The coach's own Egyptian voices, a woman and a man, made on the phone with
 * no internet. korrasti_voice.py turns the words into phonemes with espeak-ng,
 * voice.onnx turns the phonemes into sound.
 */
public final class CoachVoice {
    public interface Listener {
        /** It said everything, or couldn't. Not called when it was hushed. */
        void done(boolean failed);
    }

    private static final String TAG = "CoachVoice";
    private static final int RATE = 24000;
    private static final long MAN = 0, WOMAN = 1;

    private final Context context;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private volatile int turn; // goes up with every new thing to say, and to stop
    private OrtSession session;
    private PyObject reader;

    public CoachVoice(Context context) {
        this.context = context.getApplicationContext();
    }

    private File program() {
        return new File(context.getApplicationInfo().nativeLibraryDir, "libkorrasti_reader.so");
    }

    /** Whether this phone can run it at all (not on old 32-bit ones). */
    public boolean available() {
        return program().canExecute();
    }

    /** Says {@code text} in a man's or a woman's voice, to a man or a woman. */
    public void speak(String text, boolean woman, boolean toWoman, Listener listener) {
        final int mine = ++turn;
        worker.execute(() -> {
            boolean failed = false;
            try {
                if (mine == turn) say(text, woman, toWoman, mine);
            } catch (Throwable e) {
                Log.e(TAG, "speak", e);
                failed = true;
            }
            if (mine == turn) listener.done(failed);
        });
    }

    public void stop() {
        turn++;
    }

    private void say(String text, boolean woman, boolean toWoman, int mine) throws Exception {
        Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO);
        load();
        List<PyObject> sentences = reader.callAttr("phonemes", text, toWoman ? "f" : "m").asList();
        if (sentences.isEmpty()) throw new IOException("nothing to say");
        AudioTrack track = null;
        long written = 0;
        try {
            for (PyObject sentence : sentences) {
                if (mine != turn) return;
                List<PyObject> parts = sentence.asList();
                float[] sound = sound(parts.get(0).toJava(long[].class), parts.get(1).toJava(long[].class), woman ? WOMAN : MAN);
                if (track == null) {
                    track = track();
                    track.play();
                }
                // A little at a time, so that it can be hushed.
                for (int at = 0; at < sound.length; ) {
                    if (mine != turn) return;
                    int n = track.write(sound, at, Math.min(RATE / 10, sound.length - at), AudioTrack.WRITE_BLOCKING);
                    if (n <= 0) throw new IOException("sound " + n);
                    at += n;
                    written += n;
                }
            }
            track.stop(); // plays out what it still holds
            long give = System.currentTimeMillis() + 3000;
            while (mine == turn && track.getPlaybackHeadPosition() < written && System.currentTimeMillis() < give) Thread.sleep(40);
        } finally {
            if (track != null) {
                if (mine != turn && track.getPlayState() == AudioTrack.PLAYSTATE_PLAYING) track.pause();
                track.release();
            }
        }
    }

    private AudioTrack track() {
        AudioFormat format = new AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_FLOAT).setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build();
        AudioAttributes speech = new AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build();
        int least = AudioTrack.getMinBufferSize(RATE, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT);
        // A second and a half: the next sentence is made while this one is heard.
        return new AudioTrack(speech, format, Math.max(least, RATE * 6), AudioTrack.MODE_STREAM, 0);
    }

    private float[] sound(long[] phonemes, long[] stress, long voice) throws Exception {
        OrtEnvironment env = OrtEnvironment.getEnvironment();
        Map<String, OnnxTensor> in = new HashMap<>();
        try {
            in.put("tokens", OnnxTensor.createTensor(env, new long[][] {phonemes}));
            in.put("stress", OnnxTensor.createTensor(env, new long[][] {stress}));
            in.put("voice", OnnxTensor.createTensor(env, new long[] {voice}));
            in.put("speed", OnnxTensor.createTensor(env, new float[] {1f}));
            try (OrtSession.Result out = session.run(in)) {
                float[] sound = new float[((OnnxTensor) out.get(0)).getFloatBuffer().remaining()];
                ((OnnxTensor) out.get(0)).getFloatBuffer().get(sound);
                float peak = 0;
                for (float s : sound) peak = Math.max(peak, Math.abs(s));
                if (peak > 0.99f) for (int i = 0; i < sound.length; i++) sound[i] *= 0.99f / peak;
                return sound;
            }
        } finally {
            for (OnnxTensor t : in.values()) t.close();
        }
    }

    private void load() throws Exception {
        if (session != null) return;
        File data = unpacked();
        if (!Python.isStarted()) Python.start(new AndroidPlatform(context));
        PyObject module = Python.getInstance().getModule("korrasti_voice");
        module.callAttr("setup", data.getPath(), program().getPath());
        reader = module;
        try (OrtSession.SessionOptions options = new OrtSession.SessionOptions()) {
            options.setIntraOpNumThreads(2);
            options.addConfigEntry("session.intra_op.allow_spinning", "0");
            session = OrtEnvironment.getEnvironment().createSession(new File(data, "voice.onnx").getPath(), options);
        }
    }

    /** The voice's files, taken out of the app once after each update. */
    private File unpacked() throws Exception {
        long version = context.getPackageManager().getPackageInfo(context.getPackageName(), 0).lastUpdateTime;
        File dir = new File(context.getNoBackupFilesDir(), "coach-voice"), done = new File(dir, "done-" + version);
        if (done.exists()) return dir;
        delete(dir);
        try (ZipInputStream zip = new ZipInputStream(context.getAssets().open("voice.zip"))) {
            for (ZipEntry e = zip.getNextEntry(); e != null; e = zip.getNextEntry()) {
                File file = new File(dir, e.getName());
                if (!file.getCanonicalPath().startsWith(dir.getCanonicalPath() + File.separator)) throw new IOException(e.getName());
                if (e.isDirectory()) continue;
                file.getParentFile().mkdirs();
                try (OutputStream out = new FileOutputStream(file)) {
                    copy(zip, out);
                }
            }
        }
        if (!done.createNewFile()) throw new IOException("unpacked");
        return dir;
    }

    private static void copy(InputStream in, OutputStream out) throws IOException {
        byte[] some = new byte[1 << 16];
        for (int n = in.read(some); n > 0; n = in.read(some)) out.write(some, 0, n);
    }

    private static void delete(File file) {
        File[] inside = file.listFiles();
        if (inside != null) for (File f : inside) delete(f);
        file.delete();
    }

    public void release() {
        stop();
        worker.shutdown();
    }
}
