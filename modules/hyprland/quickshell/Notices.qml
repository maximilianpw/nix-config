pragma Singleton

import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root
    property var popups: []
    property var history: []
    property bool unread: false
    readonly property var live: server.trackedNotifications.values.filter(n => !n.transient).reverse()
    onLiveChanged: if (!live.length && !history.length) unread = false
    function hideAll() {
        const previous = popups;
        popups = [];
        for (const n of previous) if (n.transient) n.dismiss();
    }
    function clear() {
        hideAll();
        unread = false;
        history = [];
        for (const n of live.slice()) n.dismiss();
    }
    function invokeLatest() {
        const n = popups[0] ?? live[0];
        n?.actions.find(a => a.identifier === "default")?.invoke();
    }
    function show(n) {
        popups = popups.filter(p => p !== n);
        if (Desktop.page === "notifications") return;
        if (!n.transient && !n.lastGeneration) unread = true;
        if (!Desktop.popupsMuted && !n.lastGeneration) {
            const dropped = popups[2];
            popups = [n, ...popups.slice(0, 2)];
            if (dropped?.transient) dropped.dismiss();
        }
    }
    Connections {
        target: Desktop
        function onPopupsMutedChanged() { if (Desktop.popupsMuted) root.hideAll(); }
        function onPageChanged() {
            if (Desktop.page === "notifications") {
                root.hideAll();
                root.unread = false;
            }
        }
    }
    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        onNotification: notice => {
            if (notice.transient && (Desktop.popupsMuted || Desktop.page === "notifications" || notice.lastGeneration)) return;
            // Desktop toggles use the same libnotify hint for successive status changes.
            const group = notice.hints["x-canonical-private-synchronous"];
            if (group) {
                for (const n of root.live.slice()) {
                    if (n.appName === notice.appName && n.hints["x-canonical-private-synchronous"] === group) n.dismiss();
                }
            }
            notice.tracked = true;
            root.show(notice);
        }
    }
    Instantiator {
        model: server.trackedNotifications
        delegate: Timer {
            id: expiry
            required property var modelData
            // D-Bus timeouts are milliseconds. Zero requests a persistent notification.
            interval: modelData.expireTimeout > 0 ? modelData.expireTimeout : 6000
            readonly property bool expires: modelData.expireTimeout !== 0 && (modelData.expireTimeout > 0 || modelData.urgency !== NotificationUrgency.Critical)
            running: expires
            onTriggered: modelData.expire()
            property Connections events: Connections {
                target: expiry.modelData
                function updated() {
                    if (expiry.expires) expiry.restart();
                    else expiry.stop();
                    root.show(expiry.modelData);
                }
                function onSummaryChanged() { updated(); }
                function onBodyChanged() { updated(); }
                function onExpireTimeoutChanged() { updated(); }
                function onHintsChanged() { updated(); }
                function onActionsChanged() { updated(); }
                function onImageChanged() { updated(); }
                function onClosed(reason) {
                    const note = expiry.modelData;
                    root.popups = root.popups.filter(p => p !== note);
                    if (reason === NotificationCloseReason.Expired && !note.transient) {
                        // Quickshell destroys the notification and its actions after this signal.
                        const item = {appName: note.appName, summary: note.summary, body: note.body};
                        root.history = [item, ...root.history].slice(0, 50);
                    }
                }
            }
        }
    }
}
