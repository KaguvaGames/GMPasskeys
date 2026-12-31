// ##### extgen :: Auto-generated file do not edit!! #####

package ${YYAndroidPackageName};

import java.nio.ByteBuffer;
import java.util.*;
import ${YYAndroidPackageName}.GMExtWire;
import ${YYAndroidPackageName}.GMExtWire.GMFunction;
import ${YYAndroidPackageName}.GMExtWire.GMValue;

public abstract class GMPasskeysInternal extends RunnerSocial implements GMPasskeysInterface {

    public String __EXT_NATIVE____passkeys_native_info()
    {
        String __result = __passkeys_native_info();
        return __result;
    }

    public double __EXT_NATIVE____passkeys_native_start(String kind, String question, String lines)
    {
        double __result = __passkeys_native_start(kind, question, lines);
        return (double)__result;
    }

    public String __EXT_NATIVE____passkeys_native_look()
    {
        String __result = __passkeys_native_look();
        return __result;
    }

    public double __EXT_NATIVE____passkeys_native_cancel()
    {
        double __result = __passkeys_native_cancel();
        return (double)__result;
    }

    public double __EXT_NATIVE____passkeys_native_end()
    {
        __passkeys_native_end();
        return 0;
    }

}