package com.dolabi.app;

import android.content.ComponentName;
import android.content.Context;
import android.content.pm.ActivityInfo;
import android.test.InstrumentationTestCase;

public final class UCropActivityManifestTest extends InstrumentationTestCase {
    public void testDefaultCropActivityIsRegisteredAndPrivate() throws Exception {
        Context context = getInstrumentation().getTargetContext();
        ActivityInfo activityInfo = context.getPackageManager().getActivityInfo(
                new ComponentName(context, "com.yalantis.ucrop.UCropActivity"),
                0);

        assertNotNull(activityInfo);
        assertFalse("Crop activity must not be externally exposed", activityInfo.exported);
    }
}
