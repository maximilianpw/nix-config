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
    property var hovered: null
    property var received: ({})
    onPopupsChanged: if (hovered && !popups.includes(hovered)) hovered = null
    function timestamp(note) { return note.receivedAt ?? received[note.id] ?? 0; }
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
        if (!n.transient) {
            received[n.id] = Date.now();
            receivedChanged();
        }
        if (Desktop.page === "notifications") return;
        if (!n.transient && !n.lastGeneration) unread = true;
        if (!Desktop.dnd && !n.lastGeneration) {
            const others = popups.filter(p => p !== n);
            // Like DankMaterialShell's NotificationService (LICENSE.DankMaterialShell),
            // evict the oldest unhovered card, not the one being read.
            const oldest = others.length - 1;
            const evict = others[oldest] === hovered ? oldest - 1 : oldest;
            const dropped = others.length >= 3 ? others.splice(evict, 1)[0] : null;
            popups = [n, ...others];
            if (dropped?.transient) dropped.dismiss();
        }
    }
    Connections {
        target: Desktop
        function onDndChanged() { if (Desktop.dnd) root.hideAll(); }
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
            if (notice.transient && (Desktop.dnd || Desktop.page === "notifications" || notice.lastGeneration)) return;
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
            // D-Bus timeouts are milliseconds. Preserve the remaining time on hover.
            property real deadline: 0
            readonly property bool held: root.hovered === modelData
            function schedule() {
                stop();
                const timeout = modelData.expireTimeout;
                if (timeout === 0 || (timeout < 0 && modelData.urgency === NotificationUrgency.Critical)) {
                    deadline = 0;
                    return;
                }
                interval = timeout > 0 ? timeout : 6000;
                deadline = Date.now() + interval;
                if (!held) start();
            }
            Component.onCompleted: schedule()
            onHeldChanged: {
                if (!deadline) return;
                if (held) {
                    stop();
                    interval = Math.max(1, deadline - Date.now());
                } else {
                    deadline = Date.now() + interval;
                    start();
                }
            }
            onTriggered: modelData.expire()
            property Connections events: Connections {
                target: expiry.modelData
                function updated() {
                    expiry.schedule();
                    root.show(expiry.modelData);
                }
                function onSummaryChanged() { updated(); }
                function onBodyChanged() { updated(); }
                function onExpireTimeoutChanged() { updated(); }
                function onUrgencyChanged() { updated(); }
                function onHintsChanged() { updated(); }
                function onActionsChanged() { updated(); }
                function onImageChanged() { updated(); }
                function onClosed(reason) {
                    const note = expiry.modelData;
                    root.popups = root.popups.filter(p => p !== note);
                    if (reason === NotificationCloseReason.Expired && !note.transient) {
                        // Quickshell destroys the notification and its actions after this signal.
                        const item = {appName: note.appName, desktopEntry: note.desktopEntry, summary: note.summary, body: note.body, receivedAt: root.timestamp(note)};
                        root.history = [item, ...root.history].slice(0, 50);
                    }
                    delete root.received[note.id];
                }
            }
        }
    }
}
