#ifndef MEFISH_WEATHER_H
#define MEFISH_WEATHER_H

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>

class MeFishConfig;

class MeFishWeather : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool hasData READ hasData NOTIFY updated)
    Q_PROPERTY(QString city READ city NOTIFY updated)
    Q_PROPERTY(int temperature READ temperature NOTIFY updated)
    Q_PROPERTY(QString iconUrl READ iconUrl NOTIFY updated)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY updated)

public:
    explicit MeFishWeather(MeFishConfig *config, QObject *parent = nullptr);
    static MeFishWeather *instance();

    bool hasData() const;
    QString city() const;
    int temperature() const;
    QString iconUrl() const;
    bool busy() const { return m_busy; }
    QString lastError() const { return m_lastError; }

    Q_INVOKABLE void searchAndSetCity(const QString &query);
    Q_INVOKABLE void refresh(bool force = false);
    Q_INVOKABLE void setOff();

signals:
    void updated();
    void busyChanged();
    void citySearchDone(bool ok, const QString &message);

private:
    void loadCache();
    void saveCache() const;
    QString iconNameFor(int wmoCode, int tempC, bool isDay) const;

    MeFishConfig *m_config = nullptr;
    QNetworkAccessManager m_nam;

    bool m_hasCached = false;
    double m_tempC = 0.0;
    int m_code = -1;
    bool m_isDay = true;
    qint64 m_fetchedAt = 0;
    bool m_busy = false;
    QString m_lastError;
};

#endif // MEFISH_WEATHER_H
