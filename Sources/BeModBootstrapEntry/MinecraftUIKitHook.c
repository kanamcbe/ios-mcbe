#include "BeModBootstrapEntry.h"
#include <objc/message.h>
#include <objc/runtime.h>
#include <dispatch/dispatch.h>
#include <TargetConditionals.h>

#if TARGET_OS_IOS
#include <stdbool.h>
#include <stdio.h>
#if defined(__APPLE__)
#include <os/log.h>
#endif

/* Version-pinned first attachment seam for Minecraft Bedrock iOS 1.26.71.
 * The class and selector were found in the target binary metadata. We only
 * add/replace the subclass implementation, call its previous implementation,
 * then ask Swift to attach to UIViewController.view on the main thread.
 * This is not a game API hook and does not imply native MOD support.
 */

typedef void (*ViewDidLayoutSubviewsIMP)(id, SEL);
extern void BeModAttachOverlayToView(void *hostView);

static ViewDidLayoutSubviewsIMP bemod_original_layout = NULL;
static volatile int32_t bemod_hook_installed = 0;
static int32_t bemod_install_attempts = 0;

/* The image constructor may run before Minecraft registers its classes. */
#define BEMOD_HOOK_RETRY_LIMIT 40
#define BEMOD_HOOK_RETRY_DELAY (250 * NSEC_PER_MSEC)

static bool bemod_is_subclass_of(id object, Class base) {
    if (!object || !base) return false;
    for (Class cls = object_getClass(object); cls; cls = class_getSuperclass(cls)) {
        if (cls == base) return true;
    }
    return false;
}

static void bemod_view_did_layout(id self, SEL selector) {
    ViewDidLayoutSubviewsIMP original = bemod_original_layout;
    if (original) original(self, selector);

    Class view_controller = objc_getClass("UIViewController");
    if (!bemod_is_subclass_of(self, view_controller)) return;
    id (*send_view)(id, SEL) = (id (*)(id, SEL))objc_msgSend;
    id host_view = send_view(self, sel_registerName("view"));
    if (host_view) BeModAttachOverlayToView((void *)host_view);
}

static bool bemod_install_controller_hook(void) {
    if (__atomic_load_n(&bemod_hook_installed, __ATOMIC_ACQUIRE)) return true;
    Class target = objc_getClass("minecraftpeViewController");
    Class base = objc_getClass("UIViewController");
    SEL selector = sel_registerName("viewDidLayoutSubviews");
    if (!target || !base) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] controller class unavailable; UIKit hook not installed");
        return false; /* Classes may not be registered yet. */
    }
    bool is_controller = false;
    for (Class cls = target; cls; cls = class_getSuperclass(cls)) {
        if (cls == base) { is_controller = true; break; }
    }
    if (!is_controller) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] target is not a UIViewController subclass; hook refused");
        return true; /* Definitive runtime hierarchy mismatch. */
    }
    Method method = class_getInstanceMethod(target, selector);
    if (!method) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] viewDidLayoutSubviews missing; hook refused");
        return true; /* Definitive selector mismatch. */
    }
    IMP previous = method_getImplementation(method);
    class_replaceMethod(target, selector, (IMP)bemod_view_did_layout,
                        method_getTypeEncoding(method));
    bemod_original_layout = (ViewDidLayoutSubviewsIMP)previous;
    __atomic_store_n(&bemod_hook_installed, 1, __ATOMIC_RELEASE);
    os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_DEFAULT,
                     "[BeMod] Minecraft UIViewController layout hook installed");
    return true;
}

static void bemod_install_on_main_queue(void *context) {
    (void)context;
    if (__atomic_load_n(&bemod_hook_installed, __ATOMIC_ACQUIRE)) return;

    /* Retry only while the runtime classes are not yet registered. */
    if (bemod_install_controller_hook()) return;

    if (++bemod_install_attempts >= BEMOD_HOOK_RETRY_LIMIT) {
        os_log_with_type(OS_LOG_DEFAULT, OS_LOG_TYPE_ERROR,
                         "[BeMod] UIKit hook retry limit reached; hook not installed");
        return;
    }
    dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, BEMOD_HOOK_RETRY_DELAY),
                     dispatch_get_main_queue(), NULL, bemod_install_on_main_queue);
}

void BeModInstallMinecraftUIKitHook(void) {
    dispatch_async_f(dispatch_get_main_queue(), NULL, bemod_install_on_main_queue);
}




#endif /* TARGET_OS_IOS */
