// SPDX-License-Identifier: GPL-3.0-or-later
#include "plasma.h"
#include <QFile>
#include <QOpenGLContext>
#include <QOpenGLExtraFunctions>
#include <QOpenGLFramebufferObject>
#include <QOpenGLShaderProgram>
#include <QOpenGLVertexArrayObject>
#include <QPointer>
#include <QQuickOpenGLUtils>
#include <QQuickWindow>

namespace {
QByteArray code(const QString& path, bool es) {
    QFile f(":/assets/orbita/" + path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    QByteArray src = f.readAll();
    if (!es) {
        src.replace("#version 300 es", "#version 330 core");
        src.replace("precision highp float;", "");
    }
    return src;
}
class PlasmaRenderer final : public QQuickFramebufferObject::Renderer, protected QOpenGLExtraFunctions {
  public:
    void synchronize(QQuickFramebufferObject* item) override {
        auto p = static_cast<Plasma*>(item);
        source = p;
        shape = qBound(0, p->shape, 2);
        tint = qBound(0, p->tint, 7);
        time = p->seconds();
        pulse = p->pulse;
    }
    QOpenGLFramebufferObject* createFramebufferObject(const QSize& size) override {
        int side = qBound(120, qMax(size.width(), size.height()), 800);
        return new QOpenGLFramebufferObject(side, side);
    }
    void render() override {
        if (!attempted) {
            attempted = true;
            initializeOpenGLFunctions();
            es = QOpenGLContext::currentContext()->isOpenGLES();
            valid = vao.create() && program(field, "field") && program(plasma, "plasma");
            if (!valid && source)
                QMetaObject::invokeMethod(source, "failed", Qt::QueuedConnection);
        }
        const auto side = framebufferObject()->width();
        glViewport(0, 0, side, side);
        glDisable(GL_DEPTH_TEST);
        glDisable(GL_SCISSOR_TEST);
        glDisable(GL_CULL_FACE);
        glDisable(GL_STENCIL_TEST);
        glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
        glClearColor(0, 0, 0, 0);
        glClear(GL_COLOR_BUFFER_BIT);
        if (valid) {
            constexpr uint32_t light[] = {0xffd881, 0xffca70, 0x72eaff, 0x59ffd2, 0xeaaaff, 0xffed92, 0xff8292, 0x79ffc5};
            constexpr uint32_t deep[] = {0xe31334, 0xff4412, 0x145bfd, 0x009792, 0x7d24fb, 0xe59411, 0xe40037, 0x00ae69};
            const auto rgb = [](uint32_t c) {
                return QVector3D((c >> 16 & 255) / 255.f, (c >> 8 & 255) / 255.f, (c & 255) / 255.f);
            };
            vao.bind();
            for (auto p : {&field, &plasma}) {
                p->bind();
                p->setUniformValue("screen", QVector2D(side, side));
                p->setUniformValue("t", time);
                p->setUniformValue("style", shape);
                p->setUniformValue("pulse", pulse);
                p->setUniformValue("primary", rgb(light[tint]));
                p->setUniformValue("deep", rgb(deep[tint]));
                if (p == &field) {
                    glDisable(GL_BLEND);
                    glDrawArrays(GL_TRIANGLES, 0, 3);
                } else {
                    if (!es)
                        glEnable(GL_PROGRAM_POINT_SIZE);
                    glEnable(GL_BLEND);
                    glBlendEquation(GL_FUNC_ADD);
                    glBlendFuncSeparate(GL_ONE, GL_ONE, GL_ZERO, GL_ONE);
                    constexpr int dots[] = {52500, 3100, 4500};
                    for (int i = 0; i < 3; i++) {
                        p->setUniformValue("layer", i);
                        glDrawArrays(GL_POINTS, 0, dots[i]);
                    }
                    if (!es)
                        glDisable(GL_PROGRAM_POINT_SIZE);
                }
                p->release();
            }
            vao.release();
        }
        QQuickOpenGLUtils::resetOpenGLState();
    }

  private:
    bool program(QOpenGLShaderProgram& prog, const QString& base) {
        return prog.addShaderFromSourceCode(QOpenGLShader::Vertex, code(base + ".vert", es)) &&
               prog.addShaderFromSourceCode(QOpenGLShader::Fragment, code(base + ".frag", es)) &&
               prog.link();
    }
    QPointer<Plasma> source;
    QOpenGLVertexArrayObject vao;
    QOpenGLShaderProgram field, plasma;
    int shape = 0, tint = 0;
    float time = 0, pulse = 0;
    bool attempted = false, valid = false, es = false;
};
} // namespace
Plasma::Plasma(QQuickItem* parent) : QQuickFramebufferObject(parent) {
    setMirrorVertically(true);
    m_timer.setInterval(42);
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, [this] {
        if (isVisible() && window() && window()->isExposed())
            update();
    });
    connect(this, &Plasma::styleChanged, this, &Plasma::update);
}
void Plasma::setRunning(bool active) {
    if (running() == active)
        return;
    if (active) {
        m_clock.start();
        m_timer.start();
    } else {
        m_offset += m_clock.elapsed();
        m_timer.stop();
    }
    Q_EMIT runningChanged();
}
float Plasma::seconds() const {
    return 4.25f + float((m_offset + (running() ? m_clock.elapsed() : 0)) % 3600000) / 1000.f;
}
QQuickFramebufferObject::Renderer* Plasma::createRenderer() const {
    return new PlasmaRenderer;
}
