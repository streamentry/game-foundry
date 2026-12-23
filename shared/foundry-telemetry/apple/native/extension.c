// Registers the Godot singleton "FoundryAppleNet". Every method takes and returns text:
//   seal(key, nonce, aad, clear) -> sealed    send(url, body, seconds) -> "started" or ""
//   take() -> outcome JSON or ""              cancel() -> ""              nonce() -> 12 random bytes
#include <stdlib.h>
#include <string.h>
#include "gdextension_interface.h"

char *foundry_apple_seal(const char *, const char *, const char *, const char *);
char *foundry_apple_send(const char *, const char *, const char *);
char *foundry_apple_nonce(void);
char *foundry_apple_take(void);
char *foundry_apple_cancel(void);

typedef struct { void *opaque; } GDText; // String and StringName are one pointer on 64-bit builds
enum { MAX_ARGS = 4 };
typedef struct { const char *name; int count; } Method;
static const Method METHODS[] = { { "seal", 4 }, { "send", 3 }, { "take", 0 }, { "cancel", 0 }, { "nonce", 0 } };
enum { METHOD_COUNT = sizeof METHODS / sizeof METHODS[0] };

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionInterfaceStringNewWithUtf8CharsAndLen new_text;
static GDExtensionInterfaceStringToUtf8Chars to_utf8;
static GDExtensionInterfaceVariantGetType variant_type;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass5 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionInterfaceClassdbGetMethodBind get_method;
static GDExtensionInterfaceObjectMethodBindPtrcall ptrcall;
static GDExtensionInterfaceGlobalGetSingleton get_singleton;
static GDExtensionInterfaceObjectDestroy destroy_object;
static GDExtensionVariantFromTypeConstructorFunc variant_from_text;
static GDExtensionTypeFromVariantConstructorFunc text_from_variant;
static GDExtensionPtrDestructor destroy_text;

static GDText class_name, parent_name, singleton_name, engine_name, empty_name, empty_text, method_names[5], arg_names[MAX_ARGS];
static GDExtensionObjectPtr instance;

static char *copy(GDExtensionConstStringPtr s) {
    GDExtensionInt n = to_utf8(s, NULL, 0);
    char *out = malloc((size_t)n + 1);
    if (out) { to_utf8(s, out, n); out[n] = 0; }
    return out;
}

// `out` is uninitialised memory for a String.
static void run(const Method *m, const GDExtensionConstTypePtr *args, GDText *out) {
    char *a[MAX_ARGS] = { 0 }, *result = NULL;
    int ok = 1;
    for (int i = 0; i < m->count; i++) if (!(a[i] = copy(args[i]))) ok = 0;
    if (ok) switch (m - METHODS) {
        case 0: result = foundry_apple_seal(a[0], a[1], a[2], a[3]); break;
        case 1: result = foundry_apple_send(a[0], a[1], a[2]); break;
        case 2: result = foundry_apple_take(); break;
        case 3: result = foundry_apple_cancel(); break;
        case 4: result = foundry_apple_nonce(); break;
    }
    new_text(out, result ? result : "", result ? (GDExtensionInt)strlen(result) : 0);
    free(result);
    for (int i = 0; i < m->count; i++) free(a[i]);
}

static void method_call(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *error) {
    const Method *m = data;
    if (count != m->count) {
        error->error = count > m->count ? GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
        error->expected = m->count;
        return;
    }
    for (int i = 0; i < count; i++) if (variant_type(args[i]) != GDEXTENSION_VARIANT_TYPE_STRING) {
        error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
        error->argument = i;
        error->expected = GDEXTENSION_VARIANT_TYPE_STRING;
        return;
    }
    GDText texts[MAX_ARGS], out;
    GDExtensionConstTypePtr p[MAX_ARGS];
    for (int i = 0; i < count; i++) { text_from_variant(&texts[i], (GDExtensionVariantPtr)args[i]); p[i] = &texts[i]; }
    run(m, p, &out);
    variant_from_text(ret, &out);
    destroy_text(&out);
    for (int i = 0; i < count; i++) destroy_text(&texts[i]);
}

static void method_ptrcall(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
    GDText out;
    run(data, args, &out);
    destroy_text(ret); // ptrcall hands over a constructed String
    *(GDText *)ret = out;
}

static GDExtensionObjectPtr create_instance(void *data, GDExtensionBool notify) {
    GDExtensionObjectPtr object = construct(&parent_name);
    set_instance(object, &class_name, object);
    return object;
}

static void free_instance(void *data, GDExtensionClassInstancePtr self) {}

static void initialize(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    new_name(&class_name, "FoundryAppleNetwork", 0);
    new_name(&parent_name, "Object", 0);
    new_name(&singleton_name, "FoundryAppleNet", 0);
    new_name(&engine_name, "Engine", 0);
    new_name(&empty_name, "", 0);
    new_text(&empty_text, "", 0);
    static const char *const ARGS[MAX_ARGS] = { "a", "b", "c", "d" };
    for (int i = 0; i < MAX_ARGS; i++) new_name(&arg_names[i], ARGS[i], 0);

    GDExtensionClassCreationInfo5 info;
    memset(&info, 0, sizeof info);
    info.is_exposed = 1;
    info.create_instance_func = create_instance;
    info.free_instance_func = free_instance;
    register_class(library, &class_name, &parent_name, &info);

    GDExtensionPropertyInfo returned = { GDEXTENSION_VARIANT_TYPE_STRING, &empty_name, &empty_name, 0, &empty_text, 6 };
    GDExtensionPropertyInfo params[MAX_ARGS];
    GDExtensionClassMethodArgumentMetadata meta[MAX_ARGS] = { GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE };
    for (int i = 0; i < MAX_ARGS; i++) { params[i] = returned; params[i].name = &arg_names[i]; }
    for (int i = 0; i < METHOD_COUNT; i++) {
        new_name(&method_names[i], METHODS[i].name, 0);
        GDExtensionClassMethodInfo method;
        memset(&method, 0, sizeof method);
        method.name = &method_names[i];
        method.method_userdata = (void *)&METHODS[i];
        method.call_func = method_call;
        method.ptrcall_func = method_ptrcall;
        method.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
        method.has_return_value = 1;
        method.return_value_info = &returned;
        method.argument_count = (uint32_t)METHODS[i].count;
        method.arguments_info = params;
        method.arguments_metadata = meta;
        register_method(library, &class_name, &method);
    }

    instance = create_instance(NULL, 1);
    GDText bind_name;
    new_name(&bind_name, "register_singleton", 0);
    GDExtensionConstTypePtr args[2] = { &singleton_name, &instance };
    ptrcall(get_method(&engine_name, &bind_name, 965313290), get_singleton(&engine_name), args, NULL);
}

static void deinitialize(void *data, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    free(foundry_apple_cancel());
    GDText bind_name;
    new_name(&bind_name, "unregister_singleton", 0);
    GDExtensionConstTypePtr args[1] = { &singleton_name };
    ptrcall(get_method(&engine_name, &bind_name, 3304788590), get_singleton(&engine_name), args, NULL);
    destroy_object(instance);
    instance = NULL;
    unregister_class(library, &class_name);
}

__attribute__((visibility("default")))
GDExtensionBool foundry_apple_net_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *out) {
    library = p_library;
#define LOAD(var, type, name) if (!(var = (type)get(name))) return 0
    LOAD(new_name, GDExtensionInterfaceStringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
    LOAD(new_text, GDExtensionInterfaceStringNewWithUtf8CharsAndLen, "string_new_with_utf8_chars_and_len");
    LOAD(to_utf8, GDExtensionInterfaceStringToUtf8Chars, "string_to_utf8_chars");
    LOAD(variant_type, GDExtensionInterfaceVariantGetType, "variant_get_type");
    LOAD(construct, GDExtensionInterfaceClassdbConstructObject2, "classdb_construct_object2");
    LOAD(set_instance, GDExtensionInterfaceObjectSetInstance, "object_set_instance");
    LOAD(register_class, GDExtensionInterfaceClassdbRegisterExtensionClass5, "classdb_register_extension_class5");
    LOAD(register_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
    LOAD(unregister_class, GDExtensionInterfaceClassdbUnregisterExtensionClass, "classdb_unregister_extension_class");
    LOAD(get_method, GDExtensionInterfaceClassdbGetMethodBind, "classdb_get_method_bind");
    LOAD(ptrcall, GDExtensionInterfaceObjectMethodBindPtrcall, "object_method_bind_ptrcall");
    LOAD(get_singleton, GDExtensionInterfaceGlobalGetSingleton, "global_get_singleton");
    LOAD(destroy_object, GDExtensionInterfaceObjectDestroy, "object_destroy");
    GDExtensionInterfaceGetVariantFromTypeConstructor from;
    GDExtensionInterfaceGetVariantToTypeConstructor to;
    GDExtensionInterfaceVariantGetPtrDestructor destructor;
    LOAD(from, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
    LOAD(to, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");
    LOAD(destructor, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
#undef LOAD
    if (!(variant_from_text = from(GDEXTENSION_VARIANT_TYPE_STRING)) || !(text_from_variant = to(GDEXTENSION_VARIANT_TYPE_STRING)) || !(destroy_text = destructor(GDEXTENSION_VARIANT_TYPE_STRING))) return 0;
    out->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    out->userdata = NULL;
    out->initialize = initialize;
    out->deinitialize = deinitialize;
    return 1;
}
