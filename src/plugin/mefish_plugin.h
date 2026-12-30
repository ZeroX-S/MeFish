#ifndef MEFISH_PLUGIN_H
#define MEFISH_PLUGIN_H

#include <QQmlExtensionPlugin>

class MeFishPlugin : public QQmlExtensionPlugin {
    Q_OBJECT
    Q_PLUGIN_METADATA(IID "org.qt-project.Qt.QQmlExtensionInterface")

public:
    void registerTypes(const char *uri) override;
    void initializeEngine(QQmlEngine *engine, const char *uri) override;
};

#endif // MEFISH_PLUGIN_H
