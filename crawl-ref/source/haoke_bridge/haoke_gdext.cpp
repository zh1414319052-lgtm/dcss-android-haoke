/**
 * @file
 * @brief Minimal pure C-ABI Godot 4.7.2 GDExtension wrapping DCSS 0.34.1 headless core.
 *
 * Registers class `HaokeDcssServer` (inherits `Node`) with 3 methods:
 *   - int start_server(String data_dir, String save_dir)  -> returns TCP port on 127.0.0.1
 *   - int get_port()                                      -> returns bound TCP port (0 if not ready)
 *   - void stop_server()                                  -> requests clean shutdown
 *
 * Zero godot-cpp dependency — compiles straight against Godot 4.7.2 gdextension_interface.h
 * on Android NDK (arm64-v8a / x86_64) and Windows/Linux/macOS.
 */

#include "gdextension_interface.h"
#include "haoke_tcp_bridge.h"

#include <chrono>
#include <cstring>
#include <memory>
#include <string>
#include <thread>
#include <vector>
#ifndef _WIN32
#include <unistd.h>
#endif

#ifdef __ANDROID__
#include <android/log.h>
#define GDEXT_LOG(...) __android_log_print(ANDROID_LOG_INFO, "HaokeDCSS_GDExt", __VA_ARGS__)
#else
#include <cstdio>
#define GDEXT_LOG(...) do { fprintf(stderr, "[HaokeDCSS_GDExt] "); fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); } while (0)
#endif

extern int haoke_dcss_main(int argc, char *argv[]);

namespace {

// Godot opaque 8-byte StringName & String holders (64-bit ABI)
struct RawStringName { uint64_t data = 0; };
struct RawString     { uint64_t data = 0; };

static GDExtensionClassLibraryPtr g_library = nullptr;

static GDExtensionInterfaceStringNameNewWithUtf8Chars g_sn_new = nullptr;
static GDExtensionInterfaceStringNewWithUtf8Chars g_str_new = nullptr;
static GDExtensionInterfaceStringToUtf8Chars g_str_to_utf8 = nullptr;
static GDExtensionInterfaceVariantGetPtrDestructor g_get_dtor = nullptr;
static GDExtensionInterfaceGetVariantFromTypeConstructor g_var_from_type = nullptr;
static GDExtensionInterfaceGetVariantToTypeConstructor g_type_from_var = nullptr;
static GDExtensionInterfaceClassdbConstructObject2 g_construct_obj = nullptr;
static GDExtensionInterfaceObjectSetInstance g_obj_set_inst = nullptr;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 g_reg_class = nullptr;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod g_reg_method = nullptr;

static GDExtensionPtrDestructor g_sn_dtor = nullptr;
static GDExtensionPtrDestructor g_str_dtor = nullptr;
static GDExtensionVariantFromTypeConstructorFunc g_var_from_int = nullptr;
static GDExtensionTypeFromVariantConstructorFunc g_str_from_var = nullptr;

static RawStringName g_class_name;
static RawStringName g_parent_name;
static RawStringName g_empty_sn;
static RawStringName g_m_start;
static RawStringName g_m_get_port;
static RawStringName g_m_stop;
static RawStringName g_arg_data;
static RawStringName g_arg_save;

static std::string gd_variant_to_std_string(GDExtensionConstVariantPtr v)
{
    RawString rs;
    g_str_from_var(&rs, const_cast<GDExtensionVariantPtr>(v));
    GDExtensionInt len = g_str_to_utf8(&rs, nullptr, 0);
    std::string out;
    if (len > 0)
    {
        out.resize((size_t)len);
        g_str_to_utf8(&rs, &out[0], len);
    }
    if (g_str_dtor)
        g_str_dtor(&rs);
    return out;
}

static void gd_set_int_return(GDExtensionVariantPtr r_return, int64_t val)
{
    g_var_from_int(r_return, &val);
}

struct HaokeDcssServerInstance
{
    std::thread worker;
    bool started = false;
};

static HaokeDcssServerInstance *g_active_server = nullptr;

static int64_t do_start_server(HaokeDcssServerInstance *inst, const std::string &data_dir, const std::string &save_dir)
{
    if (!inst)
        return 0;
    if (inst->started && haoke_bridge_get_bound_port() > 0)
        return (int64_t)haoke_bridge_get_bound_port();

    haoke_bridge_reset_stop();
    inst->started = true;
    GDEXT_LOG("Launching DCSS 0.34.1 core thread: data=%s save=%s", data_dir.c_str(), save_dir.c_str());

    inst->worker = std::thread([data_dir, save_dir]() {
#ifndef _WIN32
        if (!data_dir.empty())
            chdir(data_dir.c_str());
#endif
        std::vector<std::string> args = {
            "dcss_core",
            "-dir", data_dir,
            "-morgue", save_dir,
            "-rc", data_dir + "/init.txt",
            "-webtiles-socket", "tcp:127.0.0.1:0",
            "-await-connection",
            "-extra-opt-last", "save_dir=" + save_dir,
            "-extra-opt-last", "language=zh",
        };
        std::vector<char *> argv;
        argv.reserve(args.size() + 1);
        for (auto &a : args)
            argv.push_back(&a[0]);
        argv.push_back(nullptr);
        try
        {
            haoke_dcss_main((int)args.size(), argv.data());
        }
        catch (...)
        {
            GDEXT_LOG("DCSS core thread exited with exception");
        }
    });
    inst->worker.detach();

    // Wait up to 8 seconds for TCP listener to bind
    for (int i = 0; i < 160; ++i)
    {
        int p = haoke_bridge_get_bound_port();
        if (p > 0)
        {
            GDEXT_LOG("DCSS core bound on 127.0.0.1:%d", p);
            return (int64_t)p;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(50));
    }
    return 0;
}

static GDExtensionObjectPtr create_instance(void * /*userdata*/, GDExtensionBool /*notify_postinit*/)
{
    GDExtensionObjectPtr obj = g_construct_obj(&g_parent_name);
    auto *inst = new HaokeDcssServerInstance();
    g_active_server = inst;
    g_obj_set_inst(obj, &g_class_name, inst);
    return obj;
}

static void free_instance(void * /*userdata*/, GDExtensionClassInstancePtr p_instance)
{
    auto *inst = static_cast<HaokeDcssServerInstance *>(p_instance);
    if (inst)
    {
        haoke_bridge_request_stop();
        if (g_active_server == inst)
            g_active_server = nullptr;
        delete inst;
    }
}

static void call_start_server(void * /*ud*/, GDExtensionClassInstancePtr p_instance,
                              const GDExtensionConstVariantPtr *p_args, GDExtensionInt p_arg_count,
                              GDExtensionVariantPtr r_return, GDExtensionCallError *r_error)
{
    if (r_error)
        r_error->error = GDEXTENSION_CALL_OK;
    std::string data_dir = (p_arg_count >= 1) ? gd_variant_to_std_string(p_args[0]) : "";
    std::string save_dir = (p_arg_count >= 2) ? gd_variant_to_std_string(p_args[1]) : data_dir;
    int64_t port = do_start_server(static_cast<HaokeDcssServerInstance *>(p_instance), data_dir, save_dir);
    if (r_return)
        gd_set_int_return(r_return, port);
}

static void ptrcall_start_server(void * /*ud*/, GDExtensionClassInstancePtr p_instance,
                                 const GDExtensionConstTypePtr *p_args, GDExtensionTypePtr r_ret)
{
    auto read_str = [](GDExtensionConstTypePtr p) -> std::string {
        GDExtensionInt len = g_str_to_utf8(p, nullptr, 0);
        std::string s;
        if (len > 0)
        {
            s.resize((size_t)len);
            g_str_to_utf8(p, &s[0], len);
        }
        return s;
    };
    int64_t port = do_start_server(static_cast<HaokeDcssServerInstance *>(p_instance),
                                   read_str(p_args[0]), read_str(p_args[1]));
    if (r_ret)
        *reinterpret_cast<int64_t *>(r_ret) = port;
}

static void call_get_port(void * /*ud*/, GDExtensionClassInstancePtr /*p_instance*/,
                          const GDExtensionConstVariantPtr * /*p_args*/, GDExtensionInt /*p_arg_count*/,
                          GDExtensionVariantPtr r_return, GDExtensionCallError *r_error)
{
    if (r_error)
        r_error->error = GDEXTENSION_CALL_OK;
    if (r_return)
        gd_set_int_return(r_return, (int64_t)haoke_bridge_get_bound_port());
}

static void ptrcall_get_port(void * /*ud*/, GDExtensionClassInstancePtr /*p_instance*/,
                             const GDExtensionConstTypePtr * /*p_args*/, GDExtensionTypePtr r_ret)
{
    if (r_ret)
        *reinterpret_cast<int64_t *>(r_ret) = (int64_t)haoke_bridge_get_bound_port();
}

static void call_stop_server(void * /*ud*/, GDExtensionClassInstancePtr /*p_instance*/,
                             const GDExtensionConstVariantPtr * /*p_args*/, GDExtensionInt /*p_arg_count*/,
                             GDExtensionVariantPtr /*r_return*/, GDExtensionCallError *r_error)
{
    if (r_error)
        r_error->error = GDEXTENSION_CALL_OK;
    haoke_bridge_request_stop();
}

static void ptrcall_stop_server(void * /*ud*/, GDExtensionClassInstancePtr /*p_instance*/,
                                const GDExtensionConstTypePtr * /*p_args*/, GDExtensionTypePtr /*r_ret*/)
{
    haoke_bridge_request_stop();
}

static void initialize_level(void * /*userdata*/, GDExtensionInitializationLevel p_level)
{
    if (p_level != GDEXTENSION_INITIALIZATION_SCENE)
        return;

    g_sn_new(&g_class_name, "HaokeDcssServer");
    g_sn_new(&g_parent_name, "Node");
    g_sn_new(&g_empty_sn, "");
    g_sn_new(&g_m_start, "start_server");
    g_sn_new(&g_m_get_port, "get_port");
    g_sn_new(&g_m_stop, "stop_server");
    g_sn_new(&g_arg_data, "data_dir");
    g_sn_new(&g_arg_save, "save_dir");

    GDExtensionClassCreationInfo6 info;
    std::memset(&info, 0, sizeof(info));
    info.is_exposed = 1;
    info.is_runtime = 1;
    info.create_instance_func = create_instance;
    info.free_instance_func = free_instance;
    g_reg_class(g_library, &g_class_name, &g_parent_name, &info);

    static RawString empty_hint;
    g_str_new(&empty_hint, "");

    // Method 1: start_server(data_dir: String, save_dir: String) -> int
    GDExtensionPropertyInfo ret_int = {
        GDEXTENSION_VARIANT_TYPE_INT, &g_empty_sn, &g_empty_sn, 0, &empty_hint, 6
    };
    GDExtensionPropertyInfo start_args[2] = {
        { GDEXTENSION_VARIANT_TYPE_STRING, &g_arg_data, &g_empty_sn, 0, &empty_hint, 6 },
        { GDEXTENSION_VARIANT_TYPE_STRING, &g_arg_save, &g_empty_sn, 0, &empty_hint, 6 }
    };
    GDExtensionClassMethodArgumentMetadata start_meta[2] = {
        GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,
        GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE
    };
    GDExtensionClassMethodInfo m_start;
    std::memset(&m_start, 0, sizeof(m_start));
    m_start.name = &g_m_start;
    m_start.call_func = call_start_server;
    m_start.ptrcall_func = ptrcall_start_server;
    m_start.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    m_start.has_return_value = 1;
    m_start.return_value_info = &ret_int;
    m_start.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    m_start.argument_count = 2;
    m_start.arguments_info = start_args;
    m_start.arguments_metadata = start_meta;
    g_reg_method(g_library, &g_class_name, &m_start);

    // Method 2: get_port() -> int
    GDExtensionClassMethodInfo m_port;
    std::memset(&m_port, 0, sizeof(m_port));
    m_port.name = &g_m_get_port;
    m_port.call_func = call_get_port;
    m_port.ptrcall_func = ptrcall_get_port;
    m_port.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    m_port.has_return_value = 1;
    m_port.return_value_info = &ret_int;
    m_port.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    g_reg_method(g_library, &g_class_name, &m_port);

    // Method 3: stop_server() -> void
    GDExtensionClassMethodInfo m_stop;
    std::memset(&m_stop, 0, sizeof(m_stop));
    m_stop.name = &g_m_stop;
    m_stop.call_func = call_stop_server;
    m_stop.ptrcall_func = ptrcall_stop_server;
    m_stop.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    g_reg_method(g_library, &g_class_name, &m_stop);

    GDEXT_LOG("Registered HaokeDcssServer GDExtension class cleanly.");
}

static void deinitialize_level(void * /*userdata*/, GDExtensionInitializationLevel p_level)
{
    if (p_level == GDEXTENSION_INITIALIZATION_SCENE)
        haoke_bridge_request_stop();
}

} // namespace

extern "C" {

#ifdef _WIN32
__declspec(dllexport)
#else
__attribute__((visibility("default")))
#endif
GDExtensionBool haoke_dcss_gdext_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
                                      GDExtensionClassLibraryPtr p_library,
                                      GDExtensionInitialization *r_initialization)
{
    g_library = p_library;
    g_sn_new = reinterpret_cast<GDExtensionInterfaceStringNameNewWithUtf8Chars>(
        p_get_proc_address("string_name_new_with_utf8_chars"));
    g_str_new = reinterpret_cast<GDExtensionInterfaceStringNewWithUtf8Chars>(
        p_get_proc_address("string_new_with_utf8_chars"));
    g_str_to_utf8 = reinterpret_cast<GDExtensionInterfaceStringToUtf8Chars>(
        p_get_proc_address("string_to_utf8_chars"));
    g_get_dtor = reinterpret_cast<GDExtensionInterfaceVariantGetPtrDestructor>(
        p_get_proc_address("variant_get_ptr_destructor"));
    g_var_from_type = reinterpret_cast<GDExtensionInterfaceGetVariantFromTypeConstructor>(
        p_get_proc_address("get_variant_from_type_constructor"));
    g_type_from_var = reinterpret_cast<GDExtensionInterfaceGetVariantToTypeConstructor>(
        p_get_proc_address("get_variant_to_type_constructor"));
    g_construct_obj = reinterpret_cast<GDExtensionInterfaceClassdbConstructObject2>(
        p_get_proc_address("classdb_construct_object3"));
    if (!g_construct_obj)
        g_construct_obj = reinterpret_cast<GDExtensionInterfaceClassdbConstructObject2>(
            p_get_proc_address("classdb_construct_object2"));
    g_obj_set_inst = reinterpret_cast<GDExtensionInterfaceObjectSetInstance>(
        p_get_proc_address("object_set_instance"));
    g_reg_class = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClass6>(
        p_get_proc_address("classdb_register_extension_class6"));
    g_reg_method = reinterpret_cast<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>(
        p_get_proc_address("classdb_register_extension_class_method"));

    if (!g_sn_new || !g_str_new || !g_str_to_utf8 || !g_construct_obj || !g_obj_set_inst || !g_reg_class || !g_reg_method)
        return 0;

    g_sn_dtor = g_get_dtor ? g_get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME) : nullptr;
    g_str_dtor = g_get_dtor ? g_get_dtor(GDEXTENSION_VARIANT_TYPE_STRING) : nullptr;
    g_var_from_int = g_var_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    g_str_from_var = g_type_from_var(GDEXTENSION_VARIANT_TYPE_STRING);

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->userdata = nullptr;
    r_initialization->initialize = initialize_level;
    r_initialization->deinitialize = deinitialize_level;
    return 1;
}

} // extern "C"
