#include "mefish_plugin.h"
#include "../core/mefish_apps.h"
#include "../core/mefish_config.h"
#include "../core/mefish_feed.h"
#include "../core/mefish_sys.h"
#include "../core/mefish_weather.h"

#include <QQmlEngine>
#include <QtQml>

static QObject *configProvider(QQmlEngine *, QJSEngine *) {
    QQmlEngine::setObjectOwnership(MeFishConfig::instance(), QQmlEngine::CppOwnership);
    return MeFishConfig::instance();
}

static QObject *appsProvider(QQmlEngine *, QJSEngine *) {
    QQmlEngine::setObjectOwnership(MeFishApps::instance(), QQmlEngine::CppOwnership);
    return MeFishApps::instance();
}

static QObject *sysProvider(QQmlEngine *, QJSEngine *) {
    QQmlEngine::setObjectOwnership(MeFishSystem::instance(), QQmlEngine::CppOwnership);
    return MeFishSystem::instance();
}

static QObject *weatherProvider(QQmlEngine *, QJSEngine *) {
    QQmlEngine::setObjectOwnership(MeFishWeather::instance(), QQmlEngine::CppOwnership);
    return MeFishWeather::instance();
}

static QObject *feedProvider(QQmlEngine *, QJSEngine *) {
    QQmlEngine::setObjectOwnership(MeFishFeed::instance(), QQmlEngine::CppOwnership);
    return MeFishFeed::instance();
}

void MeFishPlugin::registerTypes(const char *uri) {
    Q_ASSERT(QLatin1String(uri) == QLatin1String("MeFish"));
    qmlRegisterSingletonType<MeFishConfig>(uri, 1, 0, "MeFishConfig", configProvider);
    qmlRegisterSingletonType<MeFishApps>(uri, 1, 0, "MeFishApps", appsProvider);
    qmlRegisterSingletonType<MeFishSystem>(uri, 1, 0, "MeFishSystem", sysProvider);
    qmlRegisterSingletonType<MeFishWeather>(uri, 1, 0, "MeFishWeather", weatherProvider);
    qmlRegisterSingletonType<MeFishFeed>(uri, 1, 0, "MeFishFeed", feedProvider);
}

void MeFishPlugin::initializeEngine(QQmlEngine *engine, const char *uri) {
    Q_UNUSED(uri);
    if (!engine->imageProvider(QStringLiteral("mefish-icon"))) {
        engine->addImageProvider(QStringLiteral("mefish-icon"), new MeFishIconProvider(MeFishApps::instance()));
    }
}
