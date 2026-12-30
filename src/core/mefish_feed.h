#ifndef MEFISH_FEED_H
#define MEFISH_FEED_H

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QVariantList>

class MeFishConfig;

struct MeFishFeedSource {
    QString url;
    QString title;
};

struct MeFishFeedItem {
    QString key;
    QString origin;
    QString title;
    QString body;
    QString source;
    QString link;
    QString iconUrl;
    QString imageUrl;
    qint64 timestamp = 0;
};

class MeFishFeed : public QObject {
    Q_OBJECT

    Q_PROPERTY(QVariantList feedItems READ feedItems NOTIFY feedChanged)
    Q_PROPERTY(QVariantList demoNotifications READ demoNotifications NOTIFY demoChanged)
    Q_PROPERTY(QVariantList sources READ sources NOTIFY sourcesChanged)
    Q_PROPERTY(bool refreshing READ refreshing NOTIFY refreshingChanged)
    Q_PROPERTY(bool unseen READ unseen NOTIFY feedChanged)

public:
    explicit MeFishFeed(MeFishConfig *config, QObject *parent = nullptr);
    static MeFishFeed *instance();

    QVariantList feedItems() const;
    QVariantList demoNotifications() const;
    QVariantList sources() const;
    bool refreshing() const { return m_refreshing; }
    bool unseen() const { return m_unseen; }

    Q_INVOKABLE void markSeen();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void maybeAutoRefresh();
    Q_INVOKABLE void addSource(const QString &kind, const QString &input);
    Q_INVOKABLE void removeSource(const QString &url);

    Q_INVOKABLE void dismissDemoNotification(const QString &key);
    Q_INVOKABLE void clearDemoNotifications();
    Q_INVOKABLE void resetDemo();

signals:
    void feedChanged();
    void demoChanged();
    void sourcesChanged();
    void refreshingChanged();
    void sourceAddDone(bool ok, const QString &message);

private:
    void loadSources();
    void saveSources() const;
    void loadCachedItems();
    void saveCachedItems() const;
    void fetchNextSource();
    void parseFeedXml(const QByteArray &xml, const QString &originUrl, QString &outTitle, QList<MeFishFeedItem> &outItems) const;
    qint64 parseRssDate(const QString &s) const;
    QString stripHtml(const QString &html) const;
    void buildDemoData();

    MeFishConfig *m_config = nullptr;
    QNetworkAccessManager m_nam;

    QList<MeFishFeedSource> m_sources;
    QList<MeFishFeedItem> m_items;
    QVariantList m_demoNotifs;
    QVariantList m_demoFeed;
    QStringList m_fetchQueue;
    bool m_refreshing = false;
    bool m_unseen = false;
    qint64 m_lastUpdateMs = 0;
};

#endif // MEFISH_FEED_H
