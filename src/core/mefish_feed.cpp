#include "mefish_feed.h"
#include "mefish_config.h"

#include <QDateTime>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QXmlStreamReader>
#include <algorithm>

static MeFishFeed *g_feedInstance = nullptr;

MeFishFeed *MeFishFeed::instance() {
    if (!g_feedInstance) {
        g_feedInstance = new MeFishFeed(MeFishConfig::instance());
    }
    return g_feedInstance;
}

MeFishFeed::MeFishFeed(MeFishConfig *config, QObject *parent)
    : QObject(parent), m_config(config ? config : MeFishConfig::instance()) {
    if (!g_feedInstance) g_feedInstance = this;
    loadSources();
    loadCachedItems();
    buildDemoData();
    connect(m_config, &MeFishConfig::demoModeChanged, this, [this]() {
        if (m_config->demoMode()) buildDemoData();
        emit feedChanged();
        emit demoChanged();
    });
    connect(m_config, &MeFishConfig::restored, this, [this]() {
        loadSources();
        loadCachedItems();
        emit sourcesChanged();
        emit feedChanged();
        refresh();
    });
}

void MeFishFeed::buildDemoData() {
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const qint64 min = 60LL * 1000LL;
    m_demoNotifs.clear();
    auto addN = [&](const QString &key, const QString &title, const QString &sub, qint64 agoMin,
                    const QString &art, bool clearable, const QString &c1, const QString &c2, const QString &init) {
        QVariantMap m;
        m.insert(QStringLiteral("key"), key);
        m.insert(QStringLiteral("title"), title);
        m.insert(QStringLiteral("subtitle"), sub);
        m.insert(QStringLiteral("time"), now - agoMin * min);
        m.insert(QStringLiteral("iconUrl"), art.isEmpty() ? QString() : m_config->artUrl(art));
        m.insert(QStringLiteral("clearable"), clearable);
        m.insert(QStringLiteral("avatarC1"), c1);
        m.insert(QStringLiteral("avatarC2"), c2);
        m.insert(QStringLiteral("avatarInitial"), init);
        m_demoNotifs.append(m);
    };
    addN(QStringLiteral("demo:m1"), QStringLiteral("Sauna at seven? Bring the good towels"),
         QStringLiteral("Aino"), 2, QStringLiteral("n9_app_conversation.png"), true, QStringLiteral("#E8A87C"), QStringLiteral("#C38D9E"), QStringLiteral("A"));
    addN(QStringLiteral("demo:music"), QStringLiteral("Northern Lights"),
         QStringLiteral("The Snowfields"), 3, QStringLiteral("n9_app_music.png"), false, QStringLiteral("#0B1D3A"), QStringLiteral("#1F4E5F"), QStringLiteral("♪"));
    addN(QStringLiteral("demo:m2"), QStringLiteral("Found the old N9 in a drawer. Still boots!"),
         QStringLiteral("Mikko"), 9, QStringLiteral("n9_app_conversation.png"), true, QStringLiteral("#41B3A3"), QStringLiteral("#2E86AB"), QStringLiteral("M"));
    addN(QStringLiteral("demo:c"), QStringLiteral("Design review"),
         QStringLiteral("Today 14:00 · Studio 2"), 25, QStringLiteral("n9_app_calendar.png"), true, QString(), QString(), QString());
    addN(QStringLiteral("demo:g"), QStringLiteral("Your boarding pass for Helsinki"),
         QStringLiteral("Finnair"), 48, QStringLiteral("n9_app_email.png"), true, QString(), QString(), QString());

    m_demoFeed.clear();
    auto addF = [&](const QString &key, const QString &title, const QString &body, const QString &src,
                    qint64 agoMin, const QString &art, const QString &c1, const QString &c2, const QString &init) {
        QVariantMap m;
        m.insert(QStringLiteral("key"), key);
        m.insert(QStringLiteral("title"), title);
        m.insert(QStringLiteral("body"), body);
        m.insert(QStringLiteral("source"), src);
        m.insert(QStringLiteral("link"), QString());
        m.insert(QStringLiteral("time"), now - agoMin * min);
        m.insert(QStringLiteral("iconUrl"), art.isEmpty() ? QString() : m_config->artUrl(art));
        m.insert(QStringLiteral("imageUrl"), QString());
        m.insert(QStringLiteral("avatarC1"), c1);
        m.insert(QStringLiteral("avatarC2"), c2);
        m.insert(QStringLiteral("avatarInitial"), init);
        m_demoFeed.append(m);
    };
    addF(QStringLiteral("demof:yt"), QStringLiteral("MeeGo Harmattan, ten years on: the phone that got swiping right"),
         QStringLiteral("Retro Tech Lab"), QStringLiteral("YouTube"), 14,
         QStringLiteral("n9_app_youtube.png"), QStringLiteral("#FF6B6B"), QStringLiteral("#C44569"), QStringLiteral("R"));
    addF(QStringLiteral("demof:rd"), QStringLiteral("Found my N9 in a drawer and it still boots"),
         QStringLiteral("u/polar_swipe"), QStringLiteral("Nokia"), 37,
         QStringLiteral("n9_app_rss.png"), QStringLiteral("#4E7AC7"), QStringLiteral("#1B3A6B"), QStringLiteral("N"));
    addF(QStringLiteral("demof:ig"), QStringLiteral("Northern lights over the lake last night"),
         QStringLiteral("No filter, just patience and a very cold tripod."), QStringLiteral("Sailfish Feed"), 63,
         QStringLiteral("n9_app_gallery.png"), QStringLiteral("#E8A87C"), QStringLiteral("#C38D9E"), QStringLiteral("A"));
    addF(QStringLiteral("demof:rss"), QStringLiteral("The making of Nokia Pure"),
         QStringLiteral("How a typeface built for small screens became a whole brand's voice."), QStringLiteral("RSS"), 180,
         QStringLiteral("n9_app_rss.png"), QString(), QString(), QString());
}

void MeFishFeed::resetDemo() {
    buildDemoData();
    emit demoChanged();
    emit feedChanged();
}

void MeFishFeed::dismissDemoNotification(const QString &key) {
    for (int i = 0; i < m_demoNotifs.size(); ++i) {
        if (m_demoNotifs[i].toMap().value(QStringLiteral("key")).toString() == key) {
            m_demoNotifs.removeAt(i);
            emit demoChanged();
            return;
        }
    }
}

void MeFishFeed::clearDemoNotifications() {
    QVariantList kept;
    for (const QVariant &v : m_demoNotifs) {
        if (!v.toMap().value(QStringLiteral("clearable")).toBool()) kept.append(v);
    }
    m_demoNotifs = kept;
    emit demoChanged();
}

void MeFishFeed::loadSources() {
    m_sources.clear();
    QFile f(m_config->configDir() + QStringLiteral("/feeds.json"));
    if (!f.open(QIODevice::ReadOnly)) return;
    QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    for (const QJsonValue &v : o.value(QStringLiteral("sources")).toArray()) {
        QJsonObject so = v.toObject();
        QString url = so.value(QStringLiteral("url")).toString();
        if (!url.isEmpty()) {
            m_sources.append({url, so.value(QStringLiteral("title")).toString()});
        }
    }
}

void MeFishFeed::saveSources() const {
    QJsonArray arr;
    for (const auto &s : m_sources) {
        QJsonObject so;
        so.insert(QStringLiteral("url"), s.url);
        so.insert(QStringLiteral("title"), s.title);
        arr.append(so);
    }
    QJsonObject root;
    root.insert(QStringLiteral("sources"), arr);
    QFile f(m_config->configDir() + QStringLiteral("/feeds.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
    }
}

void MeFishFeed::loadCachedItems() {
    m_items.clear();
    QFile f(m_config->cacheDir() + QStringLiteral("/feed_items.json"));
    if (!f.open(QIODevice::ReadOnly)) return;
    QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    m_lastUpdateMs = o.value(QStringLiteral("updated")).toVariant().toLongLong();
    for (const QJsonValue &v : o.value(QStringLiteral("items")).toArray()) {
        QJsonObject io = v.toObject();
        MeFishFeedItem it;
        it.key = io.value(QStringLiteral("key")).toString();
        it.origin = io.value(QStringLiteral("origin")).toString();
        it.title = io.value(QStringLiteral("title")).toString();
        it.body = io.value(QStringLiteral("body")).toString();
        it.source = io.value(QStringLiteral("source")).toString();
        it.link = io.value(QStringLiteral("link")).toString();
        it.iconUrl = io.value(QStringLiteral("iconUrl")).toString();
        it.imageUrl = io.value(QStringLiteral("imageUrl")).toString();
        it.timestamp = io.value(QStringLiteral("time")).toVariant().toLongLong();
        if (!it.key.isEmpty()) m_items.append(it);
    }
}

void MeFishFeed::saveCachedItems() const {
    QJsonArray arr;
    for (const auto &it : m_items) {
        QJsonObject io;
        io.insert(QStringLiteral("key"), it.key);
        io.insert(QStringLiteral("origin"), it.origin);
        io.insert(QStringLiteral("title"), it.title);
        io.insert(QStringLiteral("body"), it.body);
        io.insert(QStringLiteral("source"), it.source);
        io.insert(QStringLiteral("link"), it.link);
        io.insert(QStringLiteral("iconUrl"), it.iconUrl);
        io.insert(QStringLiteral("imageUrl"), it.imageUrl);
        io.insert(QStringLiteral("time"), it.timestamp);
        arr.append(io);
    }
    QJsonObject root;
    root.insert(QStringLiteral("updated"), m_lastUpdateMs);
    root.insert(QStringLiteral("items"), arr);
    QFile f(m_config->cacheDir() + QStringLiteral("/feed_items.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
    }
}

QVariantList MeFishFeed::feedItems() const {
    if (m_config->demoMode()) return m_demoFeed;
    QVariantList out;
    for (const auto &it : m_items) {
        QVariantMap m;
        m.insert(QStringLiteral("key"), it.key);
        m.insert(QStringLiteral("title"), it.title);
        m.insert(QStringLiteral("body"), it.body);
        m.insert(QStringLiteral("source"), it.source);
        m.insert(QStringLiteral("link"), it.link);
        m.insert(QStringLiteral("time"), it.timestamp);
        m.insert(QStringLiteral("iconUrl"), it.iconUrl.isEmpty() ? m_config->artUrl(QStringLiteral("n9_app_rss.png")) : it.iconUrl);
        m.insert(QStringLiteral("imageUrl"), it.imageUrl);
        out.append(m);
    }
    return out;
}

QVariantList MeFishFeed::demoNotifications() const {
    return m_config->demoMode() ? m_demoNotifs : QVariantList();
}

QVariantList MeFishFeed::sources() const {
    QVariantList out;
    for (const auto &s : m_sources) {
        QVariantMap m;
        m.insert(QStringLiteral("url"), s.url);
        m.insert(QStringLiteral("title"), s.title.isEmpty() ? QUrl(s.url).host() : s.title);
        out.append(m);
    }
    return out;
}

void MeFishFeed::markSeen() {
    if (m_unseen) {
        m_unseen = false;
        emit feedChanged();
    }
}

void MeFishFeed::maybeAutoRefresh() {
    if (m_sources.isEmpty() || m_refreshing) return;
    if (QDateTime::currentMSecsSinceEpoch() - m_lastUpdateMs > 60LL * 60LL * 1000LL) {
        refresh();
    }
}

void MeFishFeed::refresh() {
    if (m_sources.isEmpty() || m_refreshing) return;
    m_fetchQueue.clear();
    for (const auto &s : m_sources) m_fetchQueue.append(s.url);
    m_refreshing = true;
    emit refreshingChanged();
    fetchNextSource();
}

void MeFishFeed::fetchNextSource() {
    if (m_fetchQueue.isEmpty()) {
        m_refreshing = false;
        m_lastUpdateMs = QDateTime::currentMSecsSinceEpoch();
        std::sort(m_items.begin(), m_items.end(), [](const MeFishFeedItem &a, const MeFishFeedItem &b) {
            return a.timestamp > b.timestamp;
        });
        while (m_items.size() > 100) m_items.removeLast();
        saveCachedItems();
        emit refreshingChanged();
        emit feedChanged();
        return;
    }

    const QString url = m_fetchQueue.takeFirst();
    QNetworkRequest req((QUrl(url)));
    req.setRawHeader("User-Agent", "Mozilla/5.0 (Linux; SailfishOS) HarmattanHome-MeFish/1.0");
    req.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
    QNetworkReply *rep = m_nam.get(req);
    connect(rep, &QNetworkReply::finished, this, [=]() {
        rep->deleteLater();
        if (rep->error() == QNetworkReply::NoError) {
            QString feedTitle;
            QList<MeFishFeedItem> parsed;
            parseFeedXml(rep->readAll(), url, feedTitle, parsed);
            if (!feedTitle.isEmpty()) {
                for (auto &s : m_sources) {
                    if (s.url == url && s.title.isEmpty()) { s.title = feedTitle; saveSources(); emit sourcesChanged(); }
                }
            }
            if (!parsed.isEmpty()) {
                QSet<QString> existingKeys;
                for (const auto &ex : m_items) existingKeys.insert(ex.key);
                for (const auto &ni : parsed) {
                    if (!existingKeys.contains(ni.key)) {
                        m_items.append(ni);
                        existingKeys.insert(ni.key);
                        m_unseen = true;
                    }
                }
            }
        }
        fetchNextSource();
    });
}

void MeFishFeed::addSource(const QString &kind, const QString &input) {
    QString v = input.trimmed();
    if (v.isEmpty()) return;
    QString stripped = v;
    stripped.remove(QRegularExpression(QStringLiteral("^https?://"), QRegularExpression::CaseInsensitiveOption));

    QString url;
    if (kind == QStringLiteral("bluesky")) {
        QString h = stripped;
        h.remove(QStringLiteral("bsky.app/profile/"));
        if (h.startsWith(QLatin1Char('@'))) h.remove(0, 1);
        h = h.section(QLatin1Char('/'), 0, 0);
        url = QStringLiteral("https://bsky.app/profile/") + h + QStringLiteral("/rss");
    } else if (kind == QStringLiteral("mastodon")) {
        QString s = stripped.startsWith(QLatin1Char('@')) ? stripped.mid(1) : stripped;
        QStringList parts = s.split(QLatin1Char('@'));
        if (parts.size() == 2) url = QStringLiteral("https://") + parts[1] + QStringLiteral("/@") + parts[0] + QStringLiteral(".rss");
        else if (stripped.contains(QStringLiteral("/@"))) url = QStringLiteral("https://") + stripped.section(QLatin1Char('?'), 0, 0) + QStringLiteral(".rss");
    } else if (kind == QStringLiteral("reddit")) {
        QString s = stripped;
        s.remove(QStringLiteral("www.reddit.com/"));
        s.remove(QStringLiteral("reddit.com/"));
        while (s.startsWith(QLatin1Char('/'))) s.remove(0, 1);
        while (s.endsWith(QLatin1Char('/'))) s.chop(1);
        if (s.startsWith(QStringLiteral("r/"))) url = QStringLiteral("https://www.reddit.com/") + s.section(QLatin1Char('?'), 0, 0) + QStringLiteral("/.rss");
        else if (s.startsWith(QStringLiteral("u/")) || s.startsWith(QStringLiteral("user/")))
            url = QStringLiteral("https://www.reddit.com/user/") + s.section(QLatin1Char('/'), 1) + QStringLiteral("/.rss");
        else url = QStringLiteral("https://www.reddit.com/r/") + s + QStringLiteral("/.rss");
    } else if (kind == QStringLiteral("tumblr")) {
        QString s = stripped.section(QLatin1Char('/'), 0, 0);
        s.remove(QStringLiteral(".tumblr.com"));
        url = QStringLiteral("https://") + s + QStringLiteral(".tumblr.com/rss");
    } else if (kind == QStringLiteral("youtube")) {
        QRegularExpression chRe(QStringLiteral("(UC[\\w\\-]{22})"));
        QRegularExpressionMatch m = chRe.match(v);
        if (m.hasMatch()) url = QStringLiteral("https://www.youtube.com/feeds/videos.xml?channel_id=") + m.captured(1);
        else url = stripped.contains(QStringLiteral("youtube.com")) ? (QStringLiteral("https://") + stripped)
                                                                  : (QStringLiteral("https://www.youtube.com/@") + stripped.remove(QRegularExpression(QStringLiteral("^@"))));
    } else {
        url = (v.startsWith(QStringLiteral("http://")) || v.startsWith(QStringLiteral("https://"))) ? v : (QStringLiteral("https://") + v);
    }

    if (url.isEmpty()) {
        emit sourceAddDone(false, QStringLiteral("Couldn't understand feed address"));
        return;
    }

    auto tryFetch = [this](const QString &feedUrl, bool allowDiscover) {
        QNetworkRequest req((QUrl(feedUrl)));
        req.setRawHeader("User-Agent", "Mozilla/5.0 (Linux; SailfishOS) HarmattanHome-MeFish/1.0");
        req.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
        QNetworkReply *rep = m_nam.get(req);
        connect(rep, &QNetworkReply::finished, this, [=]() {
            rep->deleteLater();
            if (rep->error() != QNetworkReply::NoError) {
                emit sourceAddDone(false, QStringLiteral("Couldn't reach ") + feedUrl);
                return;
            }
            const QByteArray bytes = rep->readAll();
            QString title;
            QList<MeFishFeedItem> items;
            parseFeedXml(bytes, feedUrl, title, items);
            if (!items.isEmpty()) {
                for (const auto &s : m_sources) {
                    if (s.url == feedUrl) { emit sourceAddDone(true, QStringLiteral("Already added")); return; }
                }
                m_sources.append({feedUrl, title.isEmpty() ? QUrl(feedUrl).host() : title});
                saveSources();
                for (const auto &ni : items) m_items.append(ni);
                std::sort(m_items.begin(), m_items.end(), [](const MeFishFeedItem &a, const MeFishFeedItem &b) {
                    return a.timestamp > b.timestamp;
                });
                while (m_items.size() > 100) m_items.removeLast();
                saveCachedItems();
                emit sourcesChanged();
                emit feedChanged();
                emit sourceAddDone(true, QStringLiteral("Added ") + (title.isEmpty() ? feedUrl : title));
                return;
            }
            if (allowDiscover) {
                const QString html = QString::fromUtf8(bytes);
                QString discovered;
                QRegularExpression linkRe(QStringLiteral("<link\\b[^>]*type=[\"']application/(?:rss|atom)\\+xml[\"'][^>]*href=[\"']([^\"']+)[\"']"), QRegularExpression::CaseInsensitiveOption);
                QRegularExpressionMatch lm = linkRe.match(html);
                if (lm.hasMatch()) discovered = QUrl(feedUrl).resolved(QUrl(lm.captured(1))).toString();
                if (discovered.isEmpty()) {
                    QRegularExpression ytRe(QStringLiteral("(?:channel_id=|\"(?:channelId|externalId)\":\")(UC[\\w\\-]{22})"));
                    QRegularExpressionMatch ym = ytRe.match(html);
                    if (ym.hasMatch()) discovered = QStringLiteral("https://www.youtube.com/feeds/videos.xml?channel_id=") + ym.captured(1);
                }
                if (!discovered.isEmpty() && discovered != feedUrl) {
                    QNetworkRequest dreq((QUrl(discovered)));
                    dreq.setRawHeader("User-Agent", "Mozilla/5.0 (Linux; SailfishOS) HarmattanHome-MeFish/1.0");
                    dreq.setAttribute(QNetworkRequest::FollowRedirectsAttribute, true);
                    QNetworkReply *drep = m_nam.get(dreq);
                    connect(drep, &QNetworkReply::finished, this, [=]() {
                        drep->deleteLater();
                        QString dt;
                        QList<MeFishFeedItem> di;
                        if (drep->error() == QNetworkReply::NoError) parseFeedXml(drep->readAll(), discovered, dt, di);
                        if (!di.isEmpty()) {
                            m_sources.append({discovered, dt.isEmpty() ? QUrl(discovered).host() : dt});
                            saveSources();
                            for (const auto &ni : di) m_items.append(ni);
                            std::sort(m_items.begin(), m_items.end(), [](const MeFishFeedItem &a, const MeFishFeedItem &b) {
                                return a.timestamp > b.timestamp;
                            });
                            while (m_items.size() > 100) m_items.removeLast();
                            saveCachedItems();
                            emit sourcesChanged();
                            emit feedChanged();
                            emit sourceAddDone(true, QStringLiteral("Added ") + (dt.isEmpty() ? discovered : dt));
                        } else {
                            emit sourceAddDone(false, QStringLiteral("No posts found at ") + feedUrl);
                        }
                    });
                    return;
                }
            }
            emit sourceAddDone(false, QStringLiteral("No RSS/Atom feed found at ") + feedUrl);
        });
    };
    tryFetch(url, true);
}

void MeFishFeed::removeSource(const QString &url) {
    for (int i = m_sources.size() - 1; i >= 0; --i) {
        if (m_sources[i].url == url) m_sources.removeAt(i);
    }
    for (int i = m_items.size() - 1; i >= 0; --i) {
        if (m_items[i].origin == url) m_items.removeAt(i);
    }
    saveSources();
    saveCachedItems();
    emit sourcesChanged();
    emit feedChanged();
}

QString MeFishFeed::stripHtml(const QString &html) const {
    QString s = html;
    s.remove(QRegularExpression(QStringLiteral("<[^>]*>")));
    s.replace(QStringLiteral("&amp;"), QStringLiteral("&"));
    s.replace(QStringLiteral("&lt;"), QStringLiteral("<"));
    s.replace(QStringLiteral("&gt;"), QStringLiteral(">"));
    s.replace(QStringLiteral("&quot;"), QStringLiteral("\""));
    s.replace(QStringLiteral("&#39;"), QStringLiteral("'"));
    s.replace(QStringLiteral("&nbsp;"), QStringLiteral(" "));
    return s.simplified();
}

qint64 MeFishFeed::parseRssDate(const QString &s) const {
    const QString t = s.trimmed();
    if (t.isEmpty()) return QDateTime::currentMSecsSinceEpoch();
    QDateTime dt = QDateTime::fromString(t, Qt::ISODate);
    if (dt.isValid()) return dt.toMSecsSinceEpoch();
    dt = QDateTime::fromString(t, Qt::RFC2822Date);
    if (dt.isValid()) return dt.toMSecsSinceEpoch();
    QLocale c(QLocale::C);
    const QStringList fmts = {
        QStringLiteral("ddd, dd MMM yyyy HH:mm:ss"),
        QStringLiteral("ddd, d MMM yyyy HH:mm:ss"),
        QStringLiteral("yyyy-MM-dd HH:mm:ss")
    };
    QString base = t.left(25).trimmed();
    for (const QString &fmt : fmts) {
        dt = c.toDateTime(base, fmt);
        if (dt.isValid()) return dt.toMSecsSinceEpoch();
    }
    return QDateTime::currentMSecsSinceEpoch();
}

void MeFishFeed::parseFeedXml(const QByteArray &xml, const QString &originUrl, QString &outTitle, QList<MeFishFeedItem> &outItems) const {
    QXmlStreamReader xr(xml);
    bool inItem = false;
    MeFishFeedItem cur;
    QString hostFallback = QUrl(originUrl).host().remove(QRegularExpression(QStringLiteral("^www\\.")));

    while (!xr.atEnd()) {
        xr.readNext();
        if (xr.isStartElement()) {
            const QString tag = xr.name().toString().toLower();
            if (tag == QStringLiteral("item") || tag == QStringLiteral("entry")) {
                inItem = true;
                cur = MeFishFeedItem();
                cur.origin = originUrl;
                cur.timestamp = QDateTime::currentMSecsSinceEpoch();
            } else if (!inItem) {
                if (tag == QStringLiteral("title") && outTitle.isEmpty()) {
                    outTitle = stripHtml(xr.readElementText());
                }
            } else {
                if (tag == QStringLiteral("title") && cur.title.isEmpty()) {
                    cur.title = stripHtml(xr.readElementText());
                } else if (tag == QStringLiteral("link")) {
                    QString href = xr.attributes().value(QStringLiteral("href")).toString();
                    QString rel = xr.attributes().value(QStringLiteral("rel")).toString();
                    if (!href.isEmpty() && (rel.isEmpty() || rel == QStringLiteral("alternate"))) {
                        if (cur.link.isEmpty()) cur.link = href;
                    } else if (cur.link.isEmpty()) {
                        cur.link = xr.readElementText().trimmed();
                    }
                } else if (tag == QStringLiteral("description") || tag == QStringLiteral("summary") || tag == QStringLiteral("content")) {
                    QString raw = xr.readElementText();
                    if (cur.imageUrl.isEmpty()) {
                        QRegularExpression imgRe(QStringLiteral("<img[^>]+src=[\"'](https?://[^\"']+)[\"']"), QRegularExpression::CaseInsensitiveOption);
                        QRegularExpressionMatch im = imgRe.match(raw);
                        if (im.hasMatch()) cur.imageUrl = im.captured(1);
                    }
                    QString plain = stripHtml(raw);
                    if (plain.size() > cur.body.size()) cur.body = plain.left(320);
                } else if (tag == QStringLiteral("pubdate") || tag == QStringLiteral("published") || tag == QStringLiteral("updated")) {
                    cur.timestamp = parseRssDate(xr.readElementText());
                } else if (tag == QStringLiteral("thumbnail") || tag == QStringLiteral("enclosure")) {
                    QString u = xr.attributes().value(QStringLiteral("url")).toString();
                    QString tp = xr.attributes().value(QStringLiteral("type")).toString();
                    if (!u.isEmpty() && cur.imageUrl.isEmpty() && (tag == QStringLiteral("thumbnail") || tp.startsWith(QStringLiteral("image/")))) {
                        cur.imageUrl = u;
                    }
                }
            }
        } else if (xr.isEndElement()) {
            const QString tag = xr.name().toString().toLower();
            if ((tag == QStringLiteral("item") || tag == QStringLiteral("entry")) && inItem) {
                inItem = false;
                if (!cur.title.isEmpty() || !cur.body.isEmpty()) {
                    if (cur.title.isEmpty()) { cur.title = cur.body.left(90); cur.body.clear(); }
                    cur.source = outTitle.isEmpty() ? hostFallback : outTitle;
                    cur.key = QStringLiteral("rss:") + originUrl + QLatin1Char('|') + (cur.link.isEmpty() ? cur.title : cur.link);
                    outItems.append(cur);
                    if (outItems.size() >= 25) break;
                }
            }
        }
    }
}
