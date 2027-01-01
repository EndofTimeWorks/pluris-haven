package works.endoftime.plurishaven;

import java.io.File;
import java.io.IOException;

final class ExportSourceValidator {
    private static final String EXPORT_DIRECTORY_PREFIX = "pluris-haven-export-";

    private ExportSourceValidator() {}

    static boolean isOwned(File source, File cacheDirectory, File codeCacheDirectory) {
        try {
            File canonicalSource = source.getCanonicalFile();
            File stagingDirectory = canonicalSource.getParentFile();
            if (!canonicalSource.isFile()
                    || stagingDirectory == null
                    || !stagingDirectory.getName().startsWith(EXPORT_DIRECTORY_PREFIX)) {
                return false;
            }

            File canonicalCacheDirectory = cacheDirectory.getCanonicalFile();
            File canonicalCodeCacheDirectory = codeCacheDirectory.getCanonicalFile();
            for (File parent = stagingDirectory.getParentFile();
                 parent != null;
                 parent = parent.getParentFile()) {
                if (parent.equals(canonicalCacheDirectory)
                        || parent.equals(canonicalCodeCacheDirectory)) return true;
            }
            return false;
        } catch (IOException error) {
            return false;
        }
    }
}
