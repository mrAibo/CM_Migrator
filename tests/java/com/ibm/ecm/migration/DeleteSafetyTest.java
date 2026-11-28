package com.ibm.ecm.migration;

import java.nio.file.Files;
import java.nio.file.Path;

/** Regression: DELETE only removes migrated items; ambiguous DRY_RUN values never delete. */
public final class DeleteSafetyTest {
    private static int failed = 0;

    public static void main(String[] args) throws Exception {
        Path dir = Files.createTempDirectory("cm-delete-safety-");
        MigrationJournal j = new MigrationJournal(dir.toString());
        j.init();
        j.logSuccess("migrated", "T", "sha", "dest-1");
        j.logFailure("failed", "T", "boom");
        j.logSuccess("deleted", "T", "sha", "dest-2");
        j.logDeletion("deleted", "T", "Deleted successfully");
        j.close();
        j = new MigrationJournal(dir.toString());
        j.init();

        check("delete: migrated item is enqueued", Producer.decide(j, "migrated", "T", true) == Producer.Decision.ENQUEUE);
        check("delete: unknown item is refused", Producer.decide(j, "never-seen", "T", true) == Producer.Decision.REFUSE_NOT_MIGRATED);
        check("delete: failed item is refused", Producer.decide(j, "failed", "T", true) == Producer.Decision.REFUSE_NOT_MIGRATED);
        check("delete: deleted item is skipped", Producer.decide(j, "deleted", "T", true) == Producer.Decision.SKIP_DONE);
        check("migrate: migrated item is skipped", Producer.decide(j, "migrated", "T", false) == Producer.Decision.SKIP_DONE);
        check("migrate: unknown item is enqueued", Producer.decide(j, "never-seen", "T", false) == Producer.Decision.ENQUEUE);
        j.close();

        check("DRY_RUN unset -> false", !dryRun(null));
        check("DRY_RUN=false -> false", !dryRun("false"));
        check("DRY_RUN=FALSE -> false", !dryRun(" FALSE "));
        check("DRY_RUN=true -> true", dryRun("true"));
        check("DRY_RUN=yes -> true", dryRun("yes"));
        check("DRY_RUN=1 -> true", dryRun("1"));
        check("DRY_RUN=ture (typo) -> true", dryRun("ture"));

        if (failed > 0) throw new AssertionError(failed + " check(s) failed");
        System.out.println("DeleteSafetyTest: PASS");
    }

    private static boolean dryRun(String value) throws Exception {
        Path f = Files.createTempFile("cm-dryrun-", ".properties");
        try {
            String body = "SOURCE_SSID=SRC\nDEST_SSID=DST\nMIGRATE_ITEMTYPES=A:B\n"
                    + (value == null ? "" : "DRY_RUN=" + value + "\n");
            Files.writeString(f, body);
            return new MigrationConfig(f.toString()).isDryRun();
        } finally {
            Files.deleteIfExists(f);
        }
    }

    private static void check(String name, boolean ok) {
        System.out.println((ok ? "PASS " : "FAIL ") + name);
        if (!ok) failed++;
    }
}
