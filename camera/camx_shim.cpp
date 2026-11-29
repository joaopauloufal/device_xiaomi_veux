#define LOG_TAG "veux_camx_shim"

#include <dlfcn.h>
#include <hardware/camera_common.h>
#include <log/log.h>
#include <pthread.h>
#include <system/camera_metadata.h>
#include <system/graphics.h>
#include <unistd.h>
#include <mutex>
#include <unordered_map>
#include <vector>

static std::mutex gMutex;
static std::unordered_map<int, camera_metadata_t*> gPatchedMetadata;
static int (*orig_get_camera_info)(int camera_id, struct camera_info* info) = nullptr;
static bool gHookInstalled = false;

static camera_metadata_t* patch_rear_camera_metadata(const camera_metadata_t* orig_meta) {
    if (!orig_meta) return nullptr;

    camera_metadata_ro_entry_t entry;
    if (find_camera_metadata_ro_entry(orig_meta,
                                      ANDROID_SCALER_AVAILABLE_STREAM_CONFIGURATIONS,
                                      &entry) != 0 ||
        !entry.data.i32 || entry.count == 0) {
        return nullptr;
    }

    size_t count = entry.count;
    std::vector<int32_t> configs(entry.data.i32, entry.data.i32 + count);
    bool modified = false;

    for (size_t i = 0; i + 3 < count; i += 4) {
        int32_t format   = configs[i];
        int32_t width    = configs[i + 1];
        int32_t height   = configs[i + 2];
        int32_t is_input = configs[i + 3];

        if (is_input == ANDROID_SCALER_AVAILABLE_STREAM_CONFIGURATIONS_OUTPUT &&
            (format == HAL_PIXEL_FORMAT_YCbCr_420_888 ||
             format == HAL_PIXEL_FORMAT_IMPLEMENTATION_DEFINED)) {
            if (height < 1080) {
                ALOGI("Replacing stream fmt=0x%x %dx%d -> 1920x1080", format, width, height);
                configs[i + 1] = 1920;
                configs[i + 2] = 1080;
                modified = true;
            }
        }
    }

    if (!modified) {
        return nullptr;
    }

    camera_metadata_t* cloned = clone_camera_metadata(orig_meta);
    if (!cloned) {
        ALOGE("Failed to clone camera_metadata");
        return nullptr;
    }

    if (update_camera_metadata_entry(cloned,
                                     entry.index,
                                     configs.data(),
                                     configs.size(),
                                     nullptr) != 0) {
        ALOGE("Failed to update ANDROID_SCALER_AVAILABLE_STREAM_CONFIGURATIONS at index %zu", entry.index);
        free_camera_metadata(cloned);
        return nullptr;
    }

    ALOGI("Successfully patched camera 0 stream configurations!");
    return cloned;
}

static int shim_get_camera_info(int camera_id, struct camera_info* info) {
    int ret = orig_get_camera_info(camera_id, info);
    if (ret != 0 || !info || camera_id != 0) {
        return ret;
    }

    std::lock_guard<std::mutex> lock(gMutex);
    auto it = gPatchedMetadata.find(camera_id);
    if (it != gPatchedMetadata.end()) {
        info->static_camera_characteristics = it->second;
        return ret;
    }

    camera_metadata_t* patched = patch_rear_camera_metadata(info->static_camera_characteristics);
    if (patched) {
        gPatchedMetadata[camera_id] = patched;
        info->static_camera_characteristics = patched;
    }

    return ret;
}

static bool try_install_hook() {
    std::lock_guard<std::mutex> lock(gMutex);
    if (gHookInstalled) return true;

    void* handle = dlopen("/vendor/lib64/hw/camera.qcom.so", RTLD_NOLOAD | RTLD_NOW);
    if (!handle) {
        handle = dlopen("camera.qcom.so", RTLD_NOLOAD | RTLD_NOW);
    }
    if (!handle) {
        return false;
    }

    auto* hmi = reinterpret_cast<camera_module_t*>(dlsym(handle, HAL_MODULE_INFO_SYM_AS_STR));
    if (!hmi || !hmi->get_camera_info) {
        ALOGW("camera.qcom.so loaded, but HMI symbol not ready yet");
        return false;
    }

    if (hmi->get_camera_info != shim_get_camera_info) {
        orig_get_camera_info = hmi->get_camera_info;
        hmi->get_camera_info = shim_get_camera_info;
        gHookInstalled = true;
        ALOGI("Successfully hooked HMI->get_camera_info in camera.qcom.so!");
    }
    return true;
}

static void* hook_watcher_thread(void*) {
    for (int i = 0; i < 100; ++i) {
        if (try_install_hook()) {
            return nullptr;
        }
        usleep(50000);
    }
    ALOGE("Timed out waiting for camera.qcom.so to load");
    return nullptr;
}

__attribute__((constructor))
static void init_veux_camx_shim() {
    ALOGI("veux_camx_shim constructor initialized");
    if (!try_install_hook()) {
        pthread_t tid;
        if (pthread_create(&tid, nullptr, hook_watcher_thread, nullptr) == 0) {
            pthread_detach(tid);
        }
    }
}
