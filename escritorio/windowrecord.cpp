// SPDX-License-Identifier: GPL-3.0-or-later
#include "capture.h"
#include "ext-foreign-toplevel-list.h"
#include "ext-image-capture-source.h"
#include "ext-image-copy-capture.h"
#include <QElapsedTimer>
#include <QFileInfo>
#include <QImage>
#include <QPainter>
#include <QProcess>
#include <QThread>
#include <csignal>
#include <QRegularExpression>
#include <cstring>
#include <poll.h>
#include <sys/mman.h>
#include <unistd.h>

namespace {
using Top = ext_foreign_toplevel_handle_v1;
using List = ext_foreign_toplevel_list_v1;
using Session = ext_image_copy_capture_session_v1;
using Frame = ext_image_copy_capture_frame_v1;
volatile std::sig_atomic_t stopped = 0;
void stop(int) {
    stopped = 1;
}

// The capture source is the compositor's handle, never a screen coordinate.
// An obscured window can continue to be recorded without leaking its neighbours.
struct Source {
    wl_display* display = nullptr;
    wl_shm* shm = nullptr;
    List* list = nullptr;
    Top* window = nullptr;
    ext_foreign_toplevel_image_capture_source_manager_v1* sources = nullptr;
    ext_image_copy_capture_manager_v1* manager = nullptr;
    Session* session = nullptr;
    Frame* frame = nullptr;
    QByteArray wanted;
    bool ended = false, ready = false, failed = false, changed = false;
    QSize pending, size;
    uint32_t pendingFormat = UINT32_MAX, format = UINT32_MAX;
    wl_buffer* buffer = nullptr;
    void* pixels = MAP_FAILED;
    size_t bytes = 0;
    void unmap() {
        if (buffer)
            wl_buffer_destroy(buffer);
        if (pixels != MAP_FAILED)
            munmap(pixels, bytes);
        buffer = nullptr;
        pixels = MAP_FAILED;
    }
    ~Source() {
        if (frame)
            ext_image_copy_capture_frame_v1_destroy(frame);
        if (session)
            ext_image_copy_capture_session_v1_destroy(session);
        unmap();
        if (display)
            wl_display_disconnect(display);
    }
    static Source& self(void* p) { return *static_cast<Source*>(p); }
    static void global(void* data, wl_registry* r, uint32_t name, const char* api, uint32_t) {
        auto& s = self(data);
        auto bind = [&](const wl_interface& iface) { return wl_registry_bind(r, name, &iface, 1); };
        if (!strcmp(api, "wl_shm"))
            s.shm = static_cast<wl_shm*>(bind(wl_shm_interface));
        if (!strcmp(api, "ext_image_copy_capture_manager_v1"))
            s.manager =
                static_cast<decltype(s.manager)>(bind(ext_image_copy_capture_manager_v1_interface));
        if (!strcmp(api, "ext_foreign_toplevel_image_capture_source_manager_v1"))
            s.sources = static_cast<decltype(s.sources)>(
                bind(ext_foreign_toplevel_image_capture_source_manager_v1_interface));
        if (!strcmp(api, "ext_foreign_toplevel_list_v1")) {
            s.list = static_cast<List*>(bind(ext_foreign_toplevel_list_v1_interface));
            static const ext_foreign_toplevel_list_v1_listener watch = {
                [](void* p, List*, Top* handle) {
                    static const ext_foreign_toplevel_handle_v1_listener props = {
                        [](void* p, Top* t) {
                            if (t == self(p).window)
                                self(p).ended = true;
                            ext_foreign_toplevel_handle_v1_destroy(t);
                        },
                        [](void*, Top*) {}, [](void*, Top*, const char*) {},
                        [](void*, Top*, const char*) {},
                        [](void* p, Top* t, const char* id) {
                            if (self(p).wanted == id)
                                self(p).window = t;
                        }};
                    ext_foreign_toplevel_handle_v1_add_listener(handle, &props, p);
                },
                [](void*, List*) {}};
            ext_foreign_toplevel_list_v1_add_listener(s.list, &watch, data);
        }
    }
    bool open(const QString& id) {
        wanted = id.toUtf8();
        display = wl_display_connect(nullptr);
        if (!display)
            return false;
        auto* registry = wl_display_get_registry(display);
        static const wl_registry_listener globals = {global, [](void*, wl_registry*, uint32_t) {}};
        wl_registry_add_listener(registry, &globals, this);
        if (wl_display_roundtrip(display) < 0 || wl_display_roundtrip(display) < 0 || !shm || !list ||
            !manager || !sources || !window || ended)
            return false;
        auto* source =
            ext_foreign_toplevel_image_capture_source_manager_v1_create_source(sources, window);
        session = ext_image_copy_capture_manager_v1_create_session(
            manager, source, EXT_IMAGE_COPY_CAPTURE_MANAGER_V1_OPTIONS_PAINT_CURSORS);
        ext_image_capture_source_v1_destroy(source);
        static const ext_image_copy_capture_session_v1_listener config = {
            [](void* p, Session*, uint32_t w, uint32_t h) { self(p).pending = QSize(w, h); },
            [](void* p, Session*, uint32_t f) {
                auto& preferred = self(p).pendingFormat;
                if (f == WL_SHM_FORMAT_XRGB8888 || f == WL_SHM_FORMAT_ARGB8888 ||
                    ((f == WL_SHM_FORMAT_XBGR8888 || f == WL_SHM_FORMAT_ABGR8888) &&
                     preferred == UINT32_MAX))
                    preferred = f;
            },
            [](void*, Session*, wl_array*) {},
            [](void*, Session*, uint32_t, wl_array*) {},
            [](void* p, Session*) { self(p).changed = true; },
            [](void* p, Session*) { self(p).ended = true; }};
        ext_image_copy_capture_session_v1_add_listener(session, &config, this);
        return wl_display_roundtrip(display) >= 0 && !ended && changed;
    }
    bool allocate() {
        unmap();
        size = pending;
        format = pendingFormat;
        pendingFormat = UINT32_MAX;
        changed = false;
        if (format == UINT32_MAX || size.isEmpty() || size.width() > 16384 || size.height() > 16384 ||
            qint64(size.width()) * size.height() > 40000000)
            return false;
        bytes = size_t(size.width()) * size.height() * 4;
        const int fd = memfd_create("xiuhcoatl-window", MFD_CLOEXEC);
        if (fd < 0)
            return false;
        if (ftruncate(fd, bytes) == 0)
            pixels = mmap(nullptr, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
        if (pixels != MAP_FAILED) {
            wl_shm_pool* pool = wl_shm_create_pool(shm, fd, int(bytes));
            buffer =
                wl_shm_pool_create_buffer(pool, 0, size.width(), size.height(), size.width() * 4, format);
            wl_shm_pool_destroy(pool);
        }
        close(fd);
        return buffer;
    }
    bool request() {
        if (ended || failed || frame)
            return false;
        if (changed && !allocate())
            return false;
        static const ext_image_copy_capture_frame_v1_listener events = {
            [](void*, Frame*, uint32_t) {}, [](void*, Frame*, int32_t, int32_t, int32_t, int32_t) {},
            [](void*, Frame*, uint32_t, uint32_t, uint32_t) {},
            [](void* p, Frame* f) {
                ext_image_copy_capture_frame_v1_destroy(f);
                self(p).frame = nullptr;
                self(p).ready = true;
            },
            [](void* p, Frame* f, uint32_t reason) {
                ext_image_copy_capture_frame_v1_destroy(f);
                self(p).frame = nullptr;
                if (reason == EXT_IMAGE_COPY_CAPTURE_FRAME_V1_FAILURE_REASON_STOPPED)
                    self(p).ended = true;
                else if (reason != EXT_IMAGE_COPY_CAPTURE_FRAME_V1_FAILURE_REASON_BUFFER_CONSTRAINTS)
                    self(p).failed = true;
            }};
        frame = ext_image_copy_capture_session_v1_create_frame(session);
        ext_image_copy_capture_frame_v1_add_listener(frame, &events, this);
        ext_image_copy_capture_frame_v1_attach_buffer(frame, buffer);
        ext_image_copy_capture_frame_v1_damage_buffer(frame, 0, 0, size.width(), size.height());
        ext_image_copy_capture_frame_v1_capture(frame);
        return wl_display_flush(display) >= 0 || errno == EAGAIN;
    }
    bool wait(int ms) {
        pollfd s{wl_display_get_fd(display), POLLIN, 0};
        int rc = poll(&s, 1, ms);
        if (rc < 0)
            return errno == EINTR;
        return rc == 0 || wl_display_dispatch(display) >= 0;
    }
    QImage read(const QSize& target) {
        ready = false;
        auto f = (format == WL_SHM_FORMAT_XRGB8888 || format == WL_SHM_FORMAT_ARGB8888)
                     ? QImage::Format_RGB32
                     : QImage::Format_RGBX8888;
        QImage img(static_cast<uchar*>(pixels), size.width(), size.height(), size.width() * 4, f);
        if (size == target && f == QImage::Format_RGB32)
            return img.copy();
        // Keep the encoded dimensions stable if the window is resized.
        QImage output(target, QImage::Format_RGB32);
        output.fill(Qt::black);
        QPainter p(&output);
        auto dest = size.scaled(target, Qt::KeepAspectRatio);
        p.drawImage(QRect((target.width() - dest.width()) / 2, (target.height() - dest.height()) / 2,
                          dest.width(), dest.height()),
                    img);
        return output;
    }
};
} // namespace

int recordWindow(const QStringList& args) {
    if ((args.size() != 3 && args.size() != 4) || args[0].isEmpty() || !QFileInfo(args[1]).isAbsolute() ||
        !(args[1].endsWith(".mp4") || args[1].endsWith(".mkv")))
        return 2;
    std::signal(SIGINT, stop);
    std::signal(SIGTERM, stop);
    Source src;
    if (!src.open(args[0]) || !src.request())
        return 3;
    QSize size = src.size;
    if (args.size() == 4) {
        // Preserve a recording's initial canvas when the paused window resizes.
        const auto match = QRegularExpression("^([0-9]{1,5})x([0-9]{1,5})$").match(args[3]);
        size = QSize(match.captured(1).toInt(), match.captured(2).toInt());
        if (size.isEmpty() || size.width() > 16384 || size.height() > 16384 ||
            qint64(size.width()) * size.height() > 67108864)
            return 2;
    }
    QStringList cmd{"-hide_banner",
                    "-loglevel",
                    "error",
                    "-nostdin",
                    "-n",
                    "-f",
                    "rawvideo",
                    "-pixel_format",
                    "bgra",
                    "-video_size",
                    QString("%1x%2").arg(size.width()).arg(size.height()),
                    "-framerate",
                    "30",
                    "-use_wallclock_as_timestamps",
                    "1",
                    "-i",
                    "pipe:0"};
    if (!args[2].isEmpty())
        cmd << "-f" << "pulse" << "-i" << args[2] << "-c:a" << "aac" << "-shortest";
    cmd << "-vf" << "pad=ceil(iw/2)*2:ceil(ih/2)*2" << "-fps_mode" << "vfr" << "-pix_fmt" << "yuv420p"
        << "-c:v" << "libx264" << "-preset" << "veryfast" << "-crf" << "19" << "-bf" << "0";
    if (args[1].endsWith(".mp4"))
        cmd << "-movflags" << "+faststart";
    cmd << args[1];
    QProcess encoder;
    encoder.setProcessChannelMode(QProcess::ForwardedErrorChannel);
    encoder.start("ffmpeg", cmd, QIODevice::WriteOnly);
    if (!encoder.waitForStarted(3000))
        return 4;
    QElapsedTimer clock;
    clock.start();
    QImage latest;
    qint64 next = 0, sent = -1;
    while (!stopped && !src.ended && !src.failed) {
        if (!src.wait(int(qBound<qint64>(0LL, next - clock.elapsed(), 34LL))))
            break;
        if (src.ended || src.failed || stopped)
            break;
        const auto now = clock.elapsed();
        if (now < next)
            continue;
        next = now + 33;
        bool dirty = src.ready;
        if (dirty)
            latest = src.read(size);
        if (!src.frame && !src.request())
            break;
        if (latest.isNull()) {
            if (now > 3500)
                break;
            continue;
        }
        if (!dirty && sent >= 0 && now - sent < 240)
            continue;
        if (encoder.write(reinterpret_cast<const char*>(latest.constBits()), latest.sizeInBytes()) < 0)
            break;
        while (encoder.bytesToWrite() > 0 && encoder.waitForBytesWritten(2000)) {
        }
        if (encoder.bytesToWrite() > 0 || encoder.state() != QProcess::Running)
            break;
        sent = now;
    }
    encoder.closeWriteChannel();
    if (!encoder.waitForFinished(6000)) {
        encoder.terminate();
        if (!encoder.waitForFinished(2000)) {
            encoder.kill();
            encoder.waitForFinished(1500);
        }
    }
    return sent >= 0 && encoder.exitStatus() == QProcess::NormalExit && encoder.exitCode() == 0 &&
                   !src.failed
               ? 0
               : 5;
}
