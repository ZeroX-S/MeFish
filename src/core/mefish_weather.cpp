#include "mefish_weather.h"
#include "mefish_config.h"

#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QUrl>
#include <cmath>

static MeFishWeather *g_weatherInstance = nullptr;

MeFishWeather *MeFishWeather::instance() {
    if (!g_weatherInstance) {
        g_weatherInstance = new MeFishWeather(MeFishConfig::instance());
    }
    return g_weatherInstance;
}

MeFishWeather::MeFishWeather(MeFishConfig *config, QObject *parent)
    : QObject(parent), m_config(config ? config : MeFishConfig::instance()) {
    if (!g_weatherInstance) g_weatherInstance = this;
    loadCache();
    connect(m_config, &MeFishConfig::weatherChanged, this, [this]() { emit updated(); });
    connect(m_config, &MeFishConfig::demoModeChanged, this, [this]() { emit updated(); });
    if (m_config->weatherMode() != QStringLiteral("off")) {
        refresh(false);
    }
}

void MeFishWeather::loadCache() {
    QFile f(m_config->cacheDir() + QStringLiteral("/weather.json"));
    if (!f.open(QIODevice::ReadOnly)) return;
    QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    if (o.contains(QStringLiteral("tempC"))) {
        m_hasCached = true;
        m_tempC = o.value(QStringLiteral("tempC")).toDouble();
        m_code = o.value(QStringLiteral("code")).toInt(-1);
        m_isDay = o.value(QStringLiteral("isDay")).toBool(true);
        m_fetchedAt = o.value(QStringLiteral("at")).toVariant().toLongLong();
    }
}

void MeFishWeather::saveCache() const {
    QJsonObject o;
    o.insert(QStringLiteral("tempC"), m_tempC);
    o.insert(QStringLiteral("code"), m_code);
    o.insert(QStringLiteral("isDay"), m_isDay);
    o.insert(QStringLiteral("at"), m_fetchedAt);
    QFile f(m_config->cacheDir() + QStringLiteral("/weather.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(o).toJson(QJsonDocument::Compact));
    }
}

bool MeFishWeather::hasData() const {
    if (m_config->demoMode()) return true;
    return m_config->weatherMode() != QStringLiteral("off") && m_hasCached;
}

QString MeFishWeather::city() const {
    if (m_config->demoMode()) return QStringLiteral("Helsinki");
    return m_config->weatherCity();
}

int MeFishWeather::temperature() const {
    const double c = m_config->demoMode() ? 18.0 : m_tempC;
    const double v = (!m_config->demoMode() && m_config->weatherFahrenheit()) ? (c * 9.0 / 5.0 + 32.0) : c;
    return qRound(v);
}

QString MeFishWeather::iconNameFor(int c, int t, bool day) const {
    if (c < 0) return QString();
    if (c <= 1 && t >= 35) return QStringLiteral("n9_weather_hot.png");
    if (c <= 1 && t <= -12) return QStringLiteral("n9_weather_cold.png");
    if (c <= 1) return day ? QStringLiteral("n9_weather_sunny.png") : QStringLiteral("n9_weather_clear.png");
    if (c == 2) return day ? QStringLiteral("n9_weather_partly_sunny.png") : QStringLiteral("n9_weather_partly_cloudy.png");
    if (c == 3) return day ? QStringLiteral("n9_weather_cloudy.png") : QStringLiteral("n9_weather_mostly_cloudy.png");
    if (c == 45 || c == 48) return QStringLiteral("n9_weather_foggy.png");
    if ((c >= 51 && c <= 55) || c == 61) return QStringLiteral("n9_weather_shower.png");
    if (c == 56 || c == 57 || c == 66 || c == 67) return QStringLiteral("n9_weather_freezing_rain.png");
    if (c == 63 || c == 65) return QStringLiteral("n9_weather_rain.png");
    if (c == 71 || c == 73 || c == 77) return QStringLiteral("n9_weather_flurries.png");
    if (c == 75 || c == 86) return QStringLiteral("n9_weather_snow.png");
    if (c == 80) return day ? QStringLiteral("n9_weather_sunny_shower.png") : QStringLiteral("n9_weather_shower.png");
    if (c == 81 || c == 82) return QStringLiteral("n9_weather_shower.png");
    if (c == 85) return day ? QStringLiteral("n9_weather_sunny_flurries.png") : QStringLiteral("n9_weather_flurries.png");
    if (c == 95) return day ? QStringLiteral("n9_weather_sunny_thunder.png") : QStringLiteral("n9_weather_shower_lightning.png");
    if (c == 96 || c == 99) return QStringLiteral("n9_weather_stormy.png");
    return QStringLiteral("n9_weather_cloudy.png");
}

QString MeFishWeather::iconUrl() const {
    if (!hasData()) return QString();
    const int c = m_config->demoMode() ? 2 : m_code;
    const int t = m_config->demoMode() ? 18 : qRound(m_tempC);
    const bool day = m_config->demoMode() ? true : m_isDay;
    const QString fn = iconNameFor(c, t, day);
    return fn.isEmpty() ? QString() : m_config->artUrl(fn);
}

void MeFishWeather::setOff() {
    m_config->setWeatherMode(QStringLiteral("off"));
    m_hasCached = false;
    QFile::remove(m_config->cacheDir() + QStringLiteral("/weather.json"));
    emit updated();
}

void MeFishWeather::searchAndSetCity(const QString &query) {
    const QString q = query.trimmed();
    if (q.isEmpty()) return;
    m_busy = true;
    emit busyChanged();

    QUrl url(QStringLiteral("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&name=") +
             QString::fromLatin1(QUrl::toPercentEncoding(q)));
    QNetworkRequest req(url);
    req.setRawHeader("User-Agent", "HarmattanHome-MeFish/1.0 (SailfishOS)");
    QNetworkReply *rep = m_nam.get(req);
    connect(rep, &QNetworkReply::finished, this, [=]() {
        rep->deleteLater();
        m_busy = false;
        emit busyChanged();
        if (rep->error() != QNetworkReply::NoError) {
            m_lastError = QStringLiteral("Network error");
            emit citySearchDone(false, QStringLiteral("Couldn't reach Open-Meteo"));
            emit updated();
            return;
        }
        QJsonArray arr = QJsonDocument::fromJson(rep->readAll()).object().value(QStringLiteral("results")).toArray();
        if (arr.isEmpty()) {
            m_lastError = QStringLiteral("City not found");
            emit citySearchDone(false, QStringLiteral("Couldn't find ") + q);
            emit updated();
            return;
        }
        QJsonObject r = arr.first().toObject();
        QString name = r.value(QStringLiteral("name")).toString();
        QString country = r.value(QStringLiteral("country")).toString();
        m_config->setWeatherCity(name);
        m_config->setWeatherLat(r.value(QStringLiteral("latitude")).toDouble());
        m_config->setWeatherLon(r.value(QStringLiteral("longitude")).toDouble());
        m_config->setWeatherMode(QStringLiteral("city"));
        m_lastError.clear();
        QString desc = country.isEmpty() ? name : (name + QStringLiteral(", ") + country);
        emit citySearchDone(true, QStringLiteral("Weather for ") + desc);
        refresh(true);
    });
}

void MeFishWeather::refresh(bool force) {
    if (m_config->weatherMode() == QStringLiteral("off") || m_busy) return;
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (!force && m_hasCached && (now - m_fetchedAt) < 30LL * 60LL * 1000LL) return;

    m_busy = true;
    emit busyChanged();
    const QString u = QStringLiteral("https://api.open-meteo.com/v1/forecast?latitude=%1&longitude=%2&current=temperature_2m,weather_code,is_day")
                          .arg(m_config->weatherLat(), 0, 'f', 3)
                          .arg(m_config->weatherLon(), 0, 'f', 3);
    QNetworkRequest req((QUrl(u)));
    req.setRawHeader("User-Agent", "HarmattanHome-MeFish/1.0 (SailfishOS)");
    QNetworkReply *rep = m_nam.get(req);
    connect(rep, &QNetworkReply::finished, this, [=]() {
        rep->deleteLater();
        m_busy = false;
        emit busyChanged();
        if (rep->error() == QNetworkReply::NoError) {
            QJsonObject cur = QJsonDocument::fromJson(rep->readAll()).object().value(QStringLiteral("current")).toObject();
            if (cur.contains(QStringLiteral("temperature_2m"))) {
                m_tempC = cur.value(QStringLiteral("temperature_2m")).toDouble();
                m_code = cur.value(QStringLiteral("weather_code")).toInt(-1);
                m_isDay = (cur.value(QStringLiteral("is_day")).toInt(1) == 1);
                m_fetchedAt = QDateTime::currentMSecsSinceEpoch();
                m_hasCached = true;
                m_lastError.clear();
                saveCache();
            }
        }
        emit updated();
    });
}
