#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQmlError>
#include <QQuickView>
#include <QScreen>
#include <QUrl>
#include <cstdio>

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("harbour-mefish"));
    app.setApplicationName(QStringLiteral("harbour-mefish"));

    bool startSettings = false;
    int demoArg = 0; // 0 = unchanged, 1 = on, -1 = off
    QString settingsPanel;
    const QStringList args = app.arguments();
    for (int i = 1; i < args.size(); ++i) {
        if (args[i] == QStringLiteral("--settings")) startSettings = true;
        else if (args[i] == QStringLiteral("--demo")) demoArg = 1;
        else if (args[i] == QStringLiteral("--no-demo")) demoArg = -1;
        else if (args[i] == QStringLiteral("--panel") && i + 1 < args.size()) {
            startSettings = true;
            settingsPanel = args[++i];
        }
    }

    QQuickView view;
    view.setColor(Qt::black);
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    QObject::connect(view.engine(), &QQmlEngine::quit, &app, &QCoreApplication::quit);

    QString qmlRoot = QStringLiteral("/usr/share/harbour-mefish/qml");
    if (!QFileInfo::exists(qmlRoot + QStringLiteral("/StandaloneMain.qml"))) {
        qmlRoot = QDir::currentPath() + QStringLiteral("/qml");
    }
    view.engine()->addImportPath(QStringLiteral("/usr/lib64/qt5/qml"));
    view.engine()->addImportPath(qmlRoot);
    view.rootContext()->setContextProperty(QStringLiteral("mefishStartSettings"), startSettings);
    view.rootContext()->setContextProperty(QStringLiteral("mefishSettingsPanel"), settingsPanel);
    view.rootContext()->setContextProperty(QStringLiteral("mefishDemoArg"), demoArg);

    view.setSource(QUrl::fromLocalFile(qmlRoot + QStringLiteral("/StandaloneMain.qml")));
    if (view.status() == QQuickView::Error) {
        for (const QQmlError &err : view.errors()) {
            fprintf(stderr, "MEFISH_QML_ERROR: %s\n", err.toString().toUtf8().constData());
        }
        fflush(stderr);
    }

    if (QScreen *scr = app.primaryScreen()) {
        view.setGeometry(scr->geometry());
    }
    view.showFullScreen();

    return app.exec();
}
