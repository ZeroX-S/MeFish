#include "mefish_sys.h"
#include "mefish_config.h"

#include <dbus/dbus.h>

#include <QCryptographicHash>
#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QEvent>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMouseEvent>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QProcess>
#include <QRegularExpression>
#include <QTouchEvent>
#include <QUrl>
#include <cmath>
#include <cstring>

struct MeFishSysWorker::Private {
    DBusConnection *sysConn = nullptr;
    DBusConnection *sesConn = nullptr;
    QString batteryDir;

    DBusConnection *ensureConn(DBusBusType t) {
        DBusConnection *&slot = (t == DBUS_BUS_SYSTEM) ? sysConn : sesConn;
        if (slot && dbus_connection_get_is_connected(slot)) return slot;
        if (slot) {
            dbus_connection_close(slot);
            dbus_connection_unref(slot);
            slot = nullptr;
        }
        DBusError err;
        dbus_error_init(&err);
        slot = dbus_bus_get_private(t, &err);
        if (dbus_error_is_set(&err)) {
            dbus_error_free(&err);
            slot = nullptr;
        }
        if (slot) dbus_connection_set_exit_on_disconnect(slot, FALSE);
        return slot;
    }

    DBusMessage *callSimple(DBusBusType t, const char *dest, const char *path,
                            const char *iface, const char *method, int timeoutMs = 350) {
        DBusConnection *conn = ensureConn(t);
        if (!conn) return nullptr;
        DBusMessage *msg = dbus_message_new_method_call(dest, path, iface, method);
        if (!msg) return nullptr;
        DBusError err;
        dbus_error_init(&err);
        DBusMessage *rep = dbus_connection_send_with_reply_and_block(conn, msg, timeoutMs, &err);
        dbus_message_unref(msg);
        if (dbus_error_is_set(&err)) {
            dbus_error_free(&err);
            if (rep) dbus_message_unref(rep);
            return nullptr;
        }
        return rep;
    }

    static QString findBatterySysfs() {
        QDir ps(QStringLiteral("/sys/class/power_supply"));
        for (const QString &name : ps.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            QFile tf(ps.filePath(name + QStringLiteral("/type")));
            if (tf.open(QIODevice::ReadOnly)) {
                if (QString::fromLatin1(tf.readAll()).trimmed().compare(QStringLiteral("Battery"), Qt::CaseInsensitive) == 0) {
                    return ps.filePath(name);
                }
            }
        }
        if (QDir(QStringLiteral("/sys/class/power_supply/qcom-battmgr-bat")).exists()) {
            return QStringLiteral("/sys/class/power_supply/qcom-battmgr-bat");
        }
        return QStringLiteral("/sys/class/power_supply/battery");
    }

    static bool extractDictString(DBusMessageIter *dict, const char *targetKey, QString &out) {
        DBusMessageIter entry;
        if (dbus_message_iter_get_arg_type(dict) != DBUS_TYPE_ARRAY) return false;
        dbus_message_iter_recurse(dict, &entry);
        while (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_DICT_ENTRY) {
            DBusMessageIter kv;
            dbus_message_iter_recurse(&entry, &kv);
            if (dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_STRING) {
                const char *k = nullptr;
                dbus_message_iter_get_basic(&kv, &k);
                if (k && std::strcmp(k, targetKey) == 0 && dbus_message_iter_next(&kv) &&
                    dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_VARIANT) {
                    DBusMessageIter val;
                    dbus_message_iter_recurse(&kv, &val);
                    if (dbus_message_iter_get_arg_type(&val) == DBUS_TYPE_STRING) {
                        const char *s = nullptr;
                        dbus_message_iter_get_basic(&val, &s);
                        if (s) { out = QString::fromUtf8(s); return true; }
                    }
                }
            }
            dbus_message_iter_next(&entry);
        }
        return false;
    }

    static bool extractDictBool(DBusMessageIter *dict, const char *targetKey, bool &out) {
        DBusMessageIter entry;
        if (dbus_message_iter_get_arg_type(dict) != DBUS_TYPE_ARRAY) return false;
        dbus_message_iter_recurse(dict, &entry);
        while (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_DICT_ENTRY) {
            DBusMessageIter kv;
            dbus_message_iter_recurse(&entry, &kv);
            if (dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_STRING) {
                const char *k = nullptr;
                dbus_message_iter_get_basic(&kv, &k);
                if (k && std::strcmp(k, targetKey) == 0 && dbus_message_iter_next(&kv) &&
                    dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_VARIANT) {
                    DBusMessageIter val;
                    dbus_message_iter_recurse(&kv, &val);
                    if (dbus_message_iter_get_arg_type(&val) == DBUS_TYPE_BOOLEAN) {
                        dbus_bool_t b = 0;
                        dbus_message_iter_get_basic(&val, &b);
                        out = (b != 0);
                        return true;
                    }
                }
            }
            dbus_message_iter_next(&entry);
        }
        return false;
    }

    static bool extractDictByte(DBusMessageIter *dict, const char *targetKey, int &out) {
        DBusMessageIter entry;
        if (dbus_message_iter_get_arg_type(dict) != DBUS_TYPE_ARRAY) return false;
        dbus_message_iter_recurse(dict, &entry);
        while (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_DICT_ENTRY) {
            DBusMessageIter kv;
            dbus_message_iter_recurse(&entry, &kv);
            if (dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_STRING) {
                const char *k = nullptr;
                dbus_message_iter_get_basic(&kv, &k);
                if (k && std::strcmp(k, targetKey) == 0 && dbus_message_iter_next(&kv) &&
                    dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_VARIANT) {
                    DBusMessageIter val;
                    dbus_message_iter_recurse(&kv, &val);
                    int t = dbus_message_iter_get_arg_type(&val);
                    if (t == DBUS_TYPE_BYTE) {
                        unsigned char b = 0;
                        dbus_message_iter_get_basic(&val, &b);
                        out = int(b);
                        return true;
                    } else if (t == DBUS_TYPE_UINT32 || t == DBUS_TYPE_INT32) {
                        dbus_uint32_t u = 0;
                        dbus_message_iter_get_basic(&val, &u);
                        out = int(u);
                        return true;
                    }
                }
            }
            dbus_message_iter_next(&entry);
        }
        return false;
    }

    void readBattery(MeFishSysSnapshot &s) {
        if (batteryDir.isEmpty()) return;
        QFile cf(batteryDir + QStringLiteral("/capacity"));
        if (cf.open(QIODevice::ReadOnly)) {
            bool ok = false;
            int lvl = QString::fromLatin1(cf.readAll()).trimmed().toInt(&ok);
            if (ok) s.batteryLevel = qBound(0, lvl, 100);
        }
        QFile sf(batteryDir + QStringLiteral("/status"));
        if (sf.open(QIODevice::ReadOnly)) {
            QString st = QString::fromLatin1(sf.readAll()).trimmed();
            s.batteryCharging = (st.compare(QStringLiteral("Charging"), Qt::CaseInsensitive) == 0);
        }
    }

    void readOfonoAndConnman(MeFishSysSnapshot &s) {
        bool offline = false;
        if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "net.connman", "/", "net.connman.Manager", "GetProperties")) {
            DBusMessageIter it;
            if (dbus_message_iter_init(r, &it)) extractDictBool(&it, "OfflineMode", offline);
            dbus_message_unref(r);
        }
        if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "net.connman", "/", "net.connman.Manager", "GetTechnologies")) {
            DBusMessageIter it, arr;
            if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_ARRAY) {
                dbus_message_iter_recurse(&it, &arr);
                while (dbus_message_iter_get_arg_type(&arr) == DBUS_TYPE_STRUCT) {
                    DBusMessageIter st;
                    dbus_message_iter_recurse(&arr, &st);
                    if (dbus_message_iter_get_arg_type(&st) == DBUS_TYPE_OBJECT_PATH && dbus_message_iter_next(&st)) {
                        QString type;
                        bool pwr = false, conn = false;
                        extractDictString(&st, "Type", type);
                        extractDictBool(&st, "Powered", pwr);
                        extractDictBool(&st, "Connected", conn);
                        if (type == QStringLiteral("wifi")) {
                            s.wifiConnected = conn;
                        } else if (type == QStringLiteral("cellular")) {
                            s.mobileDataEnabled = pwr;
                            s.mobileDataConnected = conn;
                        } else if (type == QStringLiteral("bluetooth")) {
                            s.bluetoothEnabled = pwr;
                            s.bluetoothConnected = conn;
                        }
                    }
                    dbus_message_iter_next(&arr);
                }
            }
            dbus_message_unref(r);
        }

        if (s.wifiConnected) {
            if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "net.connman", "/", "net.connman.Manager", "GetServices")) {
                DBusMessageIter it, arr;
                if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_ARRAY) {
                    dbus_message_iter_recurse(&it, &arr);
                    while (dbus_message_iter_get_arg_type(&arr) == DBUS_TYPE_STRUCT) {
                        DBusMessageIter st;
                        dbus_message_iter_recurse(&arr, &st);
                        if (dbus_message_iter_get_arg_type(&st) == DBUS_TYPE_OBJECT_PATH && dbus_message_iter_next(&st)) {
                            QString type, state, name;
                            extractDictString(&st, "Type", type);
                            extractDictString(&st, "State", state);
                            extractDictString(&st, "Name", name);
                            if (type == QStringLiteral("wifi") &&
                                (state == QStringLiteral("online") || state == QStringLiteral("ready"))) {
                                s.wifiSsid = name;
                                break;
                            }
                        }
                        dbus_message_iter_next(&arr);
                    }
                }
                dbus_message_unref(r);
            }
        }

        if (offline) {
            s.signalLevel = -3;
            return;
        }

        QStringList onlineModems, otherModems;
        if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "org.ofono", "/", "org.ofono.Manager", "GetModems")) {
            DBusMessageIter it, arr;
            if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_ARRAY) {
                dbus_message_iter_recurse(&it, &arr);
                while (dbus_message_iter_get_arg_type(&arr) == DBUS_TYPE_STRUCT) {
                    DBusMessageIter st;
                    dbus_message_iter_recurse(&arr, &st);
                    if (dbus_message_iter_get_arg_type(&st) == DBUS_TYPE_OBJECT_PATH) {
                        const char *p = nullptr;
                        dbus_message_iter_get_basic(&st, &p);
                        if (p) {
                            QString cand = QString::fromUtf8(p);
                            bool online = false;
                            if (dbus_message_iter_next(&st)) extractDictBool(&st, "Online", online);
                            if (online) onlineModems.append(cand);
                            else otherModems.append(cand);
                        }
                    }
                    dbus_message_iter_next(&arr);
                }
            }
            dbus_message_unref(r);
        }

        const QStringList allModems = onlineModems + otherModems;
        if (allModems.isEmpty()) {
            s.signalLevel = -1;
            return;
        }

        bool anySim = false;
        int bestStrength = -1;
        QString bestOp, bestTech, bestStatus;
        bool bestAttached = false;
        for (const QString &mp : allModems) {
            bool simPresent = false;
            if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "org.ofono", mp.toUtf8().constData(),
                                            "org.ofono.SimManager", "GetProperties")) {
                DBusMessageIter it;
                if (dbus_message_iter_init(r, &it)) extractDictBool(&it, "Present", simPresent);
                dbus_message_unref(r);
            }
            if (!simPresent) continue;
            anySim = true;

            int strength = 0;
            QString op, tech, regSt;
            if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "org.ofono", mp.toUtf8().constData(),
                                            "org.ofono.NetworkRegistration", "GetProperties")) {
                DBusMessageIter it;
                if (dbus_message_iter_init(r, &it)) {
                    extractDictByte(&it, "Strength", strength);
                    extractDictString(&it, "Name", op);
                    extractDictString(&it, "Technology", tech);
                    extractDictString(&it, "Status", regSt);
                }
                dbus_message_unref(r);
            }
            bool attached = false;
            if (DBusMessage *r = callSimple(DBUS_BUS_SYSTEM, "org.ofono", mp.toUtf8().constData(),
                                            "org.ofono.ConnectionManager", "GetProperties")) {
                DBusMessageIter it;
                if (dbus_message_iter_init(r, &it)) extractDictBool(&it, "Attached", attached);
                dbus_message_unref(r);
            }
            if (strength > bestStrength || (bestOp.isEmpty() && !op.trimmed().isEmpty())) {
                bestStrength = strength;
                bestOp = op.trimmed();
                bestTech = tech.trimmed().toLower();
                bestStatus = regSt.trimmed().toLower();
                bestAttached = attached;
            }
        }

        if (!anySim) {
            s.signalLevel = -2;
            return;
        }
        s.signalLevel = bestStrength <= 0 ? 0 : qBound(1, (bestStrength + 24) / 25, 4);
        s.operatorName = bestOp;
        s.roaming = (bestStatus == QStringLiteral("roaming"));
        if ((bestAttached || s.mobileDataConnected) &&
            (bestStatus == QStringLiteral("registered") || bestStatus == QStringLiteral("roaming"))) {
            if (bestTech == QStringLiteral("nr")) s.networkType = QStringLiteral("5G");
            else if (bestTech == QStringLiteral("lte")) s.networkType = QStringLiteral("4G");
            else if (bestTech == QStringLiteral("hspa")) s.networkType = QStringLiteral("3.5G");
            else if (bestTech == QStringLiteral("umts")) s.networkType = QStringLiteral("3G");
            else if (bestTech == QStringLiteral("edge")) s.networkType = QStringLiteral("2.5G");
            else if (bestTech == QStringLiteral("gsm")) s.networkType = QStringLiteral("2G");
        }
    }

    void readProfileAndAlarm(MeFishSysSnapshot &s) {
        if (DBusMessage *r = callSimple(DBUS_BUS_SESSION, "com.nokia.profiled", "/com/nokia/profiled",
                                        "com.nokia.profiled", "get_profile")) {
            DBusMessageIter it;
            if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_STRING) {
                const char *prof = nullptr;
                dbus_message_iter_get_basic(&it, &prof);
                if (prof) {
                    s.profileName = QString::fromUtf8(prof);
                    s.silentMode = (s.profileName == QStringLiteral("silent"));
                }
            }
            dbus_message_unref(r);
        }
        if (DBusMessage *r = callSimple(DBUS_BUS_SESSION, "com.nokia.time", "/com/nokia/time",
                                        "com.nokia.time", "get_alarm_present")) {
            DBusMessageIter it;
            if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_BOOLEAN) {
                dbus_bool_t b = 0;
                dbus_message_iter_get_basic(&it, &b);
                s.alarmActive = (b != 0);
            }
            dbus_message_unref(r);
        }
    }

    void readMpris(MeFishSysSnapshot &s) {
        DBusConnection *conn = ensureConn(DBUS_BUS_SESSION);
        if (!conn) return;
        DBusMessage *r = callSimple(DBUS_BUS_SESSION, "org.freedesktop.DBus", "/org/freedesktop/DBus",
                                    "org.freedesktop.DBus", "ListNames");
        if (!r) return;
        DBusMessageIter it, arr;
        QStringList players;
        if (dbus_message_iter_init(r, &it) && dbus_message_iter_get_arg_type(&it) == DBUS_TYPE_ARRAY) {
            dbus_message_iter_recurse(&it, &arr);
            while (dbus_message_iter_get_arg_type(&arr) == DBUS_TYPE_STRING) {
                const char *n = nullptr;
                dbus_message_iter_get_basic(&arr, &n);
                if (n && std::strncmp(n, "org.mpris.MediaPlayer2.", 23) == 0) {
                    players.append(QString::fromUtf8(n));
                }
                dbus_message_iter_next(&arr);
            }
        }
        dbus_message_unref(r);

        for (const QString &svc : players) {
            DBusMessage *msg = dbus_message_new_method_call(
                svc.toUtf8().constData(), "/org/mpris/MediaPlayer2",
                "org.freedesktop.DBus.Properties", "GetAll");
            if (!msg) continue;
            const char *iface = "org.mpris.MediaPlayer2.Player";
            dbus_message_append_args(msg, DBUS_TYPE_STRING, &iface, DBUS_TYPE_INVALID);
            DBusError err;
            dbus_error_init(&err);
            DBusMessage *rep = dbus_connection_send_with_reply_and_block(conn, msg, 250, &err);
            dbus_message_unref(msg);
            if (dbus_error_is_set(&err)) { dbus_error_free(&err); if (rep) dbus_message_unref(rep); continue; }
            if (!rep) continue;

            DBusMessageIter rit;
            if (dbus_message_iter_init(rep, &rit)) {
                QString pb;
                extractDictString(&rit, "PlaybackStatus", pb);
                if (pb == QStringLiteral("Playing")) {
                    s.mediaPlaying = true;
                    DBusMessageIter entry;
                    if (dbus_message_iter_get_arg_type(&rit) == DBUS_TYPE_ARRAY) {
                        dbus_message_iter_recurse(&rit, &entry);
                        while (dbus_message_iter_get_arg_type(&entry) == DBUS_TYPE_DICT_ENTRY) {
                            DBusMessageIter kv;
                            dbus_message_iter_recurse(&entry, &kv);
                            const char *k = nullptr;
                            dbus_message_iter_get_basic(&kv, &k);
                            if (k && std::strcmp(k, "Metadata") == 0 && dbus_message_iter_next(&kv) &&
                                dbus_message_iter_get_arg_type(&kv) == DBUS_TYPE_VARIANT) {
                                DBusMessageIter mdict;
                                dbus_message_iter_recurse(&kv, &mdict);
                                extractDictString(&mdict, "xesam:title", s.mediaTitle);
                                extractDictString(&mdict, "mpris:artUrl", s.mediaArtUrl);
                                DBusMessageIter me;
                                if (dbus_message_iter_get_arg_type(&mdict) == DBUS_TYPE_ARRAY) {
                                    dbus_message_iter_recurse(&mdict, &me);
                                    while (dbus_message_iter_get_arg_type(&me) == DBUS_TYPE_DICT_ENTRY) {
                                        DBusMessageIter mkv;
                                        dbus_message_iter_recurse(&me, &mkv);
                                        const char *mk = nullptr;
                                        dbus_message_iter_get_basic(&mkv, &mk);
                                        if (mk && std::strcmp(mk, "xesam:artist") == 0 && dbus_message_iter_next(&mkv) &&
                                            dbus_message_iter_get_arg_type(&mkv) == DBUS_TYPE_VARIANT) {
                                            DBusMessageIter mv;
                                            dbus_message_iter_recurse(&mkv, &mv);
                                            if (dbus_message_iter_get_arg_type(&mv) == DBUS_TYPE_ARRAY) {
                                                DBusMessageIter ma;
                                                dbus_message_iter_recurse(&mv, &ma);
                                                if (dbus_message_iter_get_arg_type(&ma) == DBUS_TYPE_STRING) {
                                                    const char *as = nullptr;
                                                    dbus_message_iter_get_basic(&ma, &as);
                                                    if (as) s.mediaArtist = QString::fromUtf8(as);
                                                }
                                            }
                                        }
                                        dbus_message_iter_next(&me);
                                    }
                                }
                            }
                            dbus_message_iter_next(&entry);
                        }
                    }
                    dbus_message_unref(rep);
                    break;
                }
            }
            dbus_message_unref(rep);
        }
    }

    void readHookAndDconf(MeFishSysSnapshot &s) {
        QFile f(QStringLiteral("/usr/share/lipstick-jolla-home-qt5/main.qml"));
        if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
            s.hookInstalled = f.readAll().contains("MEFISH_LIPSTICK_HOOK");
        }
        QProcess p;
        p.start(QStringLiteral("dconf"), {QStringLiteral("dump"), QStringLiteral("/desktop/mefish/")});
        if (p.waitForFinished(500)) {
            const QString out = QString::fromUtf8(p.readAllStandardOutput());
            for (const QString &line : out.split(QLatin1Char('\n'))) {
                const int eq = line.indexOf(QLatin1Char('='));
                if (eq <= 0) continue;
                const QString k = line.left(eq).trimmed();
                const QString v = line.mid(eq + 1).trimmed();
                const bool b = (v == QStringLiteral("true"));
                if (k == QStringLiteral("lipstick_enabled")) s.lipstickEnabled = b;
                else if (k == QStringLiteral("shell_swipe")) s.shellSwipe = b;
                else if (k == QStringLiteral("shell_top_close")) s.shellTopClose = b;
                else if (k == QStringLiteral("shell_topmenu")) s.shellTopMenu = b;
                else if (k == QStringLiteral("shell_banners")) s.shellBanners = b;
                else if (k == QStringLiteral("shell_volume")) s.shellVolume = b;
                else if (k == QStringLiteral("shell_lockscreen")) s.shellLockScreen = b;
                else if (k == QStringLiteral("shell_dock")) s.shellDock = b;
            }
        }
    }
};

MeFishSysWorker::MeFishSysWorker(QObject *parent) : QObject(parent), d(new Private) {
    d->batteryDir = Private::findBatterySysfs();
}

MeFishSysWorker::~MeFishSysWorker() {
    if (d->sysConn) {
        dbus_connection_close(d->sysConn);
        dbus_connection_unref(d->sysConn);
    }
    if (d->sesConn) {
        dbus_connection_close(d->sesConn);
        dbus_connection_unref(d->sesConn);
    }
    delete d;
}

void MeFishSysWorker::poll() {
    MeFishSysSnapshot s;
    d->readBattery(s);
    d->readOfonoAndConnman(s);
    d->readProfileAndAlarm(s);
    d->readMpris(s);
    d->readHookAndDconf(s);
    emit snapshotReady(s);
}

void MeFishSysWorker::setProfileAsync(const QString &profile) {
    DBusConnection *conn = d->ensureConn(DBUS_BUS_SESSION);
    if (!conn) return;
    DBusMessage *msg = dbus_message_new_method_call(
        "com.nokia.profiled", "/com/nokia/profiled",
        "com.nokia.profiled", "set_profile");
    if (!msg) return;
    QByteArray pUtf8 = profile.toUtf8();
    const char *pStr = pUtf8.constData();
    dbus_message_append_args(msg, DBUS_TYPE_STRING, &pStr, DBUS_TYPE_INVALID);
    DBusError err;
    dbus_error_init(&err);
    DBusMessage *rep = dbus_connection_send_with_reply_and_block(conn, msg, 300, &err);
    dbus_message_unref(msg);
    if (dbus_error_is_set(&err)) dbus_error_free(&err);
    if (rep) dbus_message_unref(rep);
    poll();
}

static MeFishSystem *g_sysInstance = nullptr;

MeFishSystem *MeFishSystem::instance() {
    if (!g_sysInstance) {
        g_sysInstance = new MeFishSystem(MeFishConfig::instance());
    }
    return g_sysInstance;
}

MeFishSystem::MeFishSystem(MeFishConfig *config, QObject *parent)
    : QObject(parent), m_config(config ? config : MeFishConfig::instance()) {
    if (!g_sysInstance) g_sysInstance = this;
    dbus_threads_init_default();
    qRegisterMetaType<MeFishSysSnapshot>("MeFishSysSnapshot");

    m_worker = new MeFishSysWorker();
    m_worker->moveToThread(&m_workerThread);
    connect(&m_workerThread, &QThread::finished, m_worker, &QObject::deleteLater);
    connect(this, &MeFishSystem::requestWorkerPoll, m_worker, &MeFishSysWorker::poll, Qt::QueuedConnection);
    connect(this, &MeFishSystem::requestWorkerSetProfile, m_worker, &MeFishSysWorker::setProfileAsync, Qt::QueuedConnection);
    connect(m_worker, &MeFishSysWorker::snapshotReady, this, &MeFishSystem::applySnapshot, Qt::QueuedConnection);
    m_workerThread.start();

    m_slowTimer.setInterval(3500);
    connect(&m_slowTimer, &QTimer::timeout, this, &MeFishSystem::requestWorkerPoll);

    m_trafficTimer.setInterval(500);
    connect(&m_trafficTimer, &QTimer::timeout, this, &MeFishSystem::pollTraffic);

    connect(m_config, &MeFishConfig::wallpaperChanged, this, &MeFishSystem::updateNowPlayingWall);

    if (QCoreApplication *app = QCoreApplication::instance()) {
        app->installEventFilter(this);
    }

    emit requestWorkerPoll();
    m_slowTimer.start();
    m_trafficTimer.start();
}

MeFishSystem::~MeFishSystem() {
    if (QCoreApplication *app = QCoreApplication::instance()) {
        app->removeEventFilter(this);
    }
    m_workerThread.quit();
    m_workerThread.wait(1500);
}

void MeFishSystem::setTrackTouch(bool on) {
    if (m_trackTouch == on) return;
    m_trackTouch = on;
    if (!on && m_touchPressed) {
        m_touchPressed = false;
        emit touchChanged();
    }
    emit trackTouchChanged();
}

void MeFishSystem::setWatchTopBarTap(bool on) {
    if (m_watchTopBarTap == on) return;
    m_watchTopBarTap = on;
    m_topTapCandidate = false;
    emit watchTopBarTapChanged();
}

bool MeFishSystem::eventFilter(QObject *watched, QEvent *event) {
    Q_UNUSED(watched);
    if ((!m_trackTouch && !m_watchTopBarTap) || !event) return false;

    const QEvent::Type t = event->type();
    if (t == QEvent::TouchBegin || t == QEvent::TouchUpdate ||
        t == QEvent::TouchEnd || t == QEvent::TouchCancel) {
        auto *te = static_cast<QTouchEvent *>(event);
        const auto &pts = te->touchPoints();
        const bool down = (t != QEvent::TouchEnd && t != QEvent::TouchCancel && !pts.isEmpty());
        qreal nx = m_touchX;
        qreal ny = m_touchY;
        if (!pts.isEmpty()) {
            const QPointF p = pts.first().screenPos();
            nx = p.x();
            ny = p.y();
        }
        if (m_watchTopBarTap) {
            const qreal maxTopY = std::max<qreal>(96.0, m_config ? qreal(m_config->cutoutSafeTop() + 14) : 96.0);
            if (t == QEvent::TouchBegin) {
                if (pts.size() == 1 && ny >= 0.0 && ny <= maxTopY) {
                    m_topTapCandidate = true;
                    m_topTapStartX = nx;
                    m_topTapStartY = ny;
                    m_topTapStartMs = QDateTime::currentMSecsSinceEpoch();
                } else {
                    m_topTapCandidate = false;
                }
            } else if (t == QEvent::TouchUpdate && m_topTapCandidate) {
                if (pts.size() > 1 ||
                    std::fabs(nx - m_topTapStartX) > 22.0 ||
                    std::fabs(ny - m_topTapStartY) > 22.0) {
                    m_topTapCandidate = false;
                }
            } else if (t == QEvent::TouchEnd && m_topTapCandidate) {
                m_topTapCandidate = false;
                const qint64 dur = QDateTime::currentMSecsSinceEpoch() - m_topTapStartMs;
                if (std::fabs(nx - m_topTapStartX) <= 22.0 &&
                    std::fabs(ny - m_topTapStartY) <= 22.0 &&
                    dur >= 0 && dur <= 500) {
                    emit topBarTapped();
                }
            } else if (t == QEvent::TouchCancel) {
                m_topTapCandidate = false;
            }
        }
        if (m_trackTouch && (down != m_touchPressed || std::fabs(nx - m_touchX) >= 1.5 || std::fabs(ny - m_touchY) >= 1.5)) {
            m_touchPressed = down;
            m_touchX = nx;
            m_touchY = ny;
            emit touchChanged();
        }
    } else if (m_trackTouch && (t == QEvent::MouseButtonPress || t == QEvent::MouseMove || t == QEvent::MouseButtonRelease)) {
        auto *me = static_cast<QMouseEvent *>(event);
        const bool down = (t != QEvent::MouseButtonRelease) && (me->buttons() != Qt::NoButton || t == QEvent::MouseButtonPress);
        const QPointF p = me->windowPos();
        if (down != m_touchPressed || std::fabs(p.x() - m_touchX) >= 1.5 || std::fabs(p.y() - m_touchY) >= 1.5) {
            m_touchPressed = down;
            m_touchX = p.x();
            m_touchY = p.y();
            emit touchChanged();
        }
    }
    return false;
}

void MeFishSystem::setActive(bool v) {
    if (m_active == v) return;
    m_active = v;
    if (m_active) {
        m_lastWifiBytes = -1;
        emit requestWorkerPoll();
        m_slowTimer.start();
        m_trafficTimer.start();
    } else {
        m_slowTimer.stop();
        m_trafficTimer.stop();
    }
    emit activeChanged();
}

void MeFishSystem::refreshNow() {
    emit requestWorkerPoll();
}

void MeFishSystem::applySnapshot(const MeFishSysSnapshot &s) {
    const bool stDiff = (s.batteryLevel != m_snap.batteryLevel ||
                         s.batteryCharging != m_snap.batteryCharging ||
                         s.signalLevel != m_snap.signalLevel ||
                         s.operatorName != m_snap.operatorName ||
                         s.networkType != m_snap.networkType ||
                         s.roaming != m_snap.roaming ||
                         s.wifiConnected != m_snap.wifiConnected ||
                         s.wifiSsid != m_snap.wifiSsid ||
                         s.mobileDataEnabled != m_snap.mobileDataEnabled ||
                         s.mobileDataConnected != m_snap.mobileDataConnected ||
                         s.bluetoothEnabled != m_snap.bluetoothEnabled ||
                         s.bluetoothConnected != m_snap.bluetoothConnected ||
                         s.silentMode != m_snap.silentMode ||
                         s.profileName != m_snap.profileName ||
                         s.alarmActive != m_snap.alarmActive);
    const bool mdDiff = (s.mediaPlaying != m_snap.mediaPlaying ||
                         s.mediaTitle != m_snap.mediaTitle ||
                         s.mediaArtist != m_snap.mediaArtist ||
                         s.mediaArtUrl != m_snap.mediaArtUrl);
    const bool lpDiff = (s.hookInstalled != m_snap.hookInstalled ||
                         s.lipstickEnabled != m_snap.lipstickEnabled ||
                         s.shellSwipe != m_snap.shellSwipe ||
                         s.shellTopClose != m_snap.shellTopClose ||
                         s.shellTopMenu != m_snap.shellTopMenu ||
                         s.shellBanners != m_snap.shellBanners ||
                         s.shellVolume != m_snap.shellVolume ||
                         s.shellLockScreen != m_snap.shellLockScreen ||
                         s.shellDock != m_snap.shellDock);
    m_snap = s;
    if (stDiff) emit statusChanged();
    if (mdDiff) {
        updateNowPlayingWall();
        emit mediaChanged();
    }
    if (lpDiff) emit lipstickStateChanged();
}

void MeFishSystem::writeDconfBoolAsync(const QString &key, bool val) {
    QProcess::startDetached(QStringLiteral("dconf"), {
        QStringLiteral("write"),
        key,
        val ? QStringLiteral("true") : QStringLiteral("false")
    });
    QTimer::singleShot(250, this, &MeFishSystem::requestWorkerPoll);
}

bool MeFishSystem::setLipstickEnabled(bool on) {
    m_snap.lipstickEnabled = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/lipstick_enabled"), on);
    return true;
}

bool MeFishSystem::setLipstickEnabledSync(bool on) {
    m_snap.lipstickEnabled = on;
    emit lipstickStateChanged();
    QProcess p;
    p.start(QStringLiteral("dconf"), {
        QStringLiteral("write"),
        QStringLiteral("/desktop/mefish/lipstick_enabled"),
        on ? QStringLiteral("true") : QStringLiteral("false")
    });
    p.waitForFinished(1500);
    QTimer::singleShot(120, this, &MeFishSystem::requestWorkerPoll);
    return true;
}

void MeFishSystem::setShellSwipe(bool on) {
    if (m_snap.shellSwipe == on) return;
    m_snap.shellSwipe = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_swipe"), on);
}

void MeFishSystem::setShellTopClose(bool on) {
    if (m_snap.shellTopClose == on) return;
    m_snap.shellTopClose = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_top_close"), on);
}

void MeFishSystem::setShellTopMenu(bool on) {
    if (m_snap.shellTopMenu == on) return;
    m_snap.shellTopMenu = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_topmenu"), on);
}

void MeFishSystem::setShellBanners(bool on) {
    if (m_snap.shellBanners == on) return;
    m_snap.shellBanners = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_banners"), on);
}

void MeFishSystem::setShellVolume(bool on) {
    if (m_snap.shellVolume == on) return;
    m_snap.shellVolume = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_volume"), on);
}

void MeFishSystem::setShellLockScreen(bool on) {
    if (m_snap.shellLockScreen == on) return;
    m_snap.shellLockScreen = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_lockscreen"), on);
}

void MeFishSystem::setShellDock(bool on) {
    if (m_snap.shellDock == on) return;
    m_snap.shellDock = on;
    emit lipstickStateChanged();
    writeDconfBoolAsync(QStringLiteral("/desktop/mefish/shell_dock"), on);
}

void MeFishSystem::setProfile(const QString &profile) {
    m_snap.profileName = profile;
    m_snap.silentMode = (profile == QStringLiteral("silent"));
    emit statusChanged();
    emit requestWorkerSetProfile(profile);
}

void MeFishSystem::updateNowPlayingWall() {
    if (!m_config->wallpaperNowPlaying() || !m_snap.mediaPlaying) {
        if (!m_nowPlayingWallUrl.isEmpty()) {
            m_nowPlayingWallUrl.clear();
            emit mediaChanged();
        }
        return;
    }
    QString mainArtist = m_snap.mediaArtist.split(
        QRegularExpression(QStringLiteral("\\s*(,|&|\\bfeat\\.?|\\bft\\.?|\\bfeaturing\\b|/|;)\\s*"),
                           QRegularExpression::CaseInsensitiveOption)).value(0).trimmed();
    if (mainArtist.isEmpty()) {
        if (m_nowPlayingWallUrl != m_snap.mediaArtUrl) {
            m_nowPlayingWallUrl = m_snap.mediaArtUrl;
            emit mediaChanged();
        }
        return;
    }
    const QString slug = QString::fromLatin1(
        QCryptographicHash::hash(mainArtist.toLower().toUtf8(), QCryptographicHash::Sha1).toHex().left(16));
    const QString dir = m_config->cacheDir() + QStringLiteral("/artists");
    QDir().mkpath(dir);
    const QString cached = dir + QLatin1Char('/') + slug + QStringLiteral(".jpg");
    const QString noneMarker = dir + QLatin1Char('/') + slug + QStringLiteral(".none");

    if (QFileInfo::exists(cached) && QFileInfo(cached).size() > 0) {
        const QString url = QUrl::fromLocalFile(cached).toString();
        if (m_nowPlayingWallUrl != url) {
            m_nowPlayingWallUrl = url;
            emit mediaChanged();
        }
    } else if (QFileInfo::exists(noneMarker)) {
        if (m_nowPlayingWallUrl != m_snap.mediaArtUrl) {
            m_nowPlayingWallUrl = m_snap.mediaArtUrl;
            emit mediaChanged();
        }
    } else {
        if (m_nowPlayingWallUrl != m_snap.mediaArtUrl) {
            m_nowPlayingWallUrl = m_snap.mediaArtUrl;
            emit mediaChanged();
        }
        if (m_lookingUpArtist != mainArtist) {
            m_lookingUpArtist = mainArtist;
            fetchDeezerArtist(mainArtist);
        }
    }
}

void MeFishSystem::fetchDeezerArtist(const QString &artist) {
    const QString slug = QString::fromLatin1(
        QCryptographicHash::hash(artist.toLower().toUtf8(), QCryptographicHash::Sha1).toHex().left(16));
    const QString dir = m_config->cacheDir() + QStringLiteral("/artists");
    const QString dst = dir + QLatin1Char('/') + slug + QStringLiteral(".jpg");
    const QString noneMarker = dir + QLatin1Char('/') + slug + QStringLiteral(".none");

    QUrl u(QStringLiteral("https://api.deezer.com/search/artist?limit=5&q=") +
           QString::fromLatin1(QUrl::toPercentEncoding(artist)));
    QNetworkRequest req(u);
    req.setRawHeader("User-Agent", "HarmattanHome-MeFish/2.0");
    QNetworkReply *rep = m_nam.get(req);
    connect(rep, &QNetworkReply::finished, this, [=]() {
        rep->deleteLater();
        QString picUrl;
        if (rep->error() == QNetworkReply::NoError) {
            QJsonArray data = QJsonDocument::fromJson(rep->readAll()).object().value(QStringLiteral("data")).toArray();
            const QString want = artist.toLower().remove(QRegularExpression(QStringLiteral("[^\\w]")));
            for (const QJsonValue &v : data) {
                QJsonObject o = v.toObject();
                QString nm = o.value(QStringLiteral("name")).toString().toLower().remove(QRegularExpression(QStringLiteral("[^\\w]")));
                if (nm == want) {
                    QString pu = o.value(QStringLiteral("picture_xl")).toString();
                    if (pu.startsWith(QStringLiteral("http")) && !pu.contains(QStringLiteral("/artist//"))) {
                        picUrl = pu;
                        break;
                    }
                }
            }
        }
        if (picUrl.isEmpty()) {
            QFile nf(noneMarker);
            if (nf.open(QIODevice::WriteOnly)) nf.close();
            m_lookingUpArtist.clear();
            return;
        }
        QNetworkRequest imgReq((QUrl(picUrl)));
        imgReq.setRawHeader("User-Agent", "HarmattanHome-MeFish/2.0");
        QNetworkReply *irep = m_nam.get(imgReq);
        connect(irep, &QNetworkReply::finished, this, [=]() {
            irep->deleteLater();
            if (irep->error() == QNetworkReply::NoError) {
                QByteArray bytes = irep->readAll();
                if (bytes.size() > 1024) {
                    QFile f(dst + QStringLiteral(".tmp"));
                    if (f.open(QIODevice::WriteOnly)) {
                        f.write(bytes);
                        f.close();
                        QFile::remove(dst);
                        QFile::rename(dst + QStringLiteral(".tmp"), dst);
                    }
                }
            }
            m_lookingUpArtist.clear();
            updateNowPlayingWall();
        });
    });
}

void MeFishSystem::pollTraffic() {
    if (!m_snap.wifiConnected) {
        if (m_wifiActive) { m_wifiActive = false; emit statusChanged(); }
        m_lastWifiBytes = -1;
        return;
    }
    QFile f(QStringLiteral("/proc/net/dev"));
    qint64 total = -1;
    if (f.open(QIODevice::ReadOnly)) {
        const QByteArray raw = f.readAll();
        for (const QByteArray &line : raw.split('\n')) {
            QByteArray t = line.trimmed();
            if (t.startsWith("wlan0:")) {
                QList<QByteArray> cols = t.mid(6).simplified().split(' ');
                if (cols.size() >= 9) {
                    total = cols[0].toLongLong() + cols[8].toLongLong();
                }
                break;
            }
        }
    }
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (total >= 0 && m_lastWifiBytes >= 0 && (total - m_lastWifiBytes) > 2048) {
        m_wifiActiveUntilMs = now + 700;
    }
    if (total >= 0) m_lastWifiBytes = total;
    const bool activeNow = (now < m_wifiActiveUntilMs);
    if (activeNow != m_wifiActive) {
        m_wifiActive = activeNow;
        emit statusChanged();
    }
}

bool MeFishSystem::sleepScreen() {
    DBusError err;
    dbus_error_init(&err);
    DBusConnection *conn = dbus_bus_get(DBUS_BUS_SYSTEM, &err);
    if (!conn || dbus_error_is_set(&err)) {
        dbus_error_free(&err);
        return false;
    }
    DBusMessage *m1 = dbus_message_new_method_call(
        "com.nokia.mce", "/com/nokia/mce/request",
        "com.nokia.mce.request", "req_display_state_off");
    if (m1) {
        dbus_connection_send(conn, m1, nullptr);
        dbus_message_unref(m1);
    }
    dbus_connection_flush(conn);
    return true;
}

void MeFishSystem::sendTestNotification(const QString &title, const QString &body) {
    QProcess::startDetached(QStringLiteral("gdbus"), {
        QStringLiteral("call"), QStringLiteral("--session"),
        QStringLiteral("--dest"), QStringLiteral("org.freedesktop.Notifications"),
        QStringLiteral("--object-path"), QStringLiteral("/org/freedesktop/Notifications"),
        QStringLiteral("--method"), QStringLiteral("org.freedesktop.Notifications.Notify"),
        QStringLiteral("MeFish"), QStringLiteral("0"), QStringLiteral("icon-m-notifications"),
        title, body, QStringLiteral("[]"),
        QStringLiteral("{\"x-nemo-preview-summary\": <\"%1\">, \"x-nemo-preview-body\": <\"%2\">}").arg(title, body),
        QStringLiteral("5000")
    });
}
