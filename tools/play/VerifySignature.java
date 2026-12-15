import java.io.OutputStream;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.jar.JarFile;
import java.util.jar.JarEntry;

class VerifySignature {
    public static void main(String[] args) throws Exception {
        byte[] expected = HexFormat.of().parseHex(System.getenv("UPLOAD_CERT_SHA256"));
        int count = 0;
        try (JarFile file = new JarFile(args[0], true)) {
            var entries = file.entries();
            while (entries.hasMoreElements()) {
                JarEntry e = entries.nextElement();
                if (e.isDirectory() || e.getName().matches("(?i)META-INF/(MANIFEST.MF|[^/]+\\.(SF|RSA|DSA|EC))")) continue;
                try (var stream = file.getInputStream(e)) { stream.transferTo(OutputStream.nullOutputStream()); }
                var signers = e.getCodeSigners();
                if (signers == null || signers.length != 1) throw new SecurityException("Unsigned or multiple signers");
                var leaf = signers[0].getSignerCertPath().getCertificates().get(0);
                if (!MessageDigest.isEqual(expected, MessageDigest.getInstance("SHA-256").digest(leaf.getEncoded())))
                    throw new SecurityException("Unexpected upload certificate");
                count++;
            }
        }
        if (count < 1) throw new SecurityException("No signed entries");
    }
}
