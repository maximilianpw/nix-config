// GNOME's --unlock only targets the login keyring. Use its private method
// for the existing default collection, with libsecret handling the transport.
#define SECRET_API_SUBJECT_TO_CHANGE
#include <libsecret/secret.h>
#include <string.h>
#include <sys/prctl.h>
#include <unistd.h>

static gboolean is_keyring_daemon(GDBusConnection *bus, const char *owner) {
    g_autoptr(GVariant) result = g_dbus_connection_call_sync(
        bus, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
        "GetConnectionUnixProcessID", g_variant_new("(s)", owner),
        G_VARIANT_TYPE("(u)"), G_DBUS_CALL_FLAGS_NONE, -1, NULL, NULL);
    if (!result)
        return FALSE;

    guint32 pid;
    g_variant_get(result, "(u)", &pid);
    g_autofree char *path = g_strdup_printf("/proc/%u/exe", pid);
    g_autofree char *exe = g_file_read_link(path, NULL);
    return g_strcmp0(exe, KEYRING_DAEMON) == 0;
}

static gboolean unlock(const char *credential) {
    // This is a system unit running as the desktop user, not a user unit.
    g_autofree char *address = g_strdup_printf("unix:path=/run/user/%u/bus", getuid());
    g_setenv("DBUS_SESSION_BUS_ADDRESS", address, FALSE);
    g_autoptr(SecretService) service = secret_service_get_sync(SECRET_SERVICE_OPEN_SESSION, NULL, NULL);
    if (!service || g_strcmp0(secret_service_get_session_algorithms(service),
                              "dh-ietf1024-sha256-aes128-cbc-pkcs7") != 0)
        return FALSE;

    // Pin the destination to the checked bus owner, not a replaceable alias.
    GDBusConnection *bus = g_dbus_proxy_get_connection(G_DBUS_PROXY(service));
    g_autofree char *owner = g_dbus_proxy_get_name_owner(G_DBUS_PROXY(service));
    if (!owner || !is_keyring_daemon(bus, owner))
        return FALSE;
    g_autofree char *path = secret_service_read_alias_dbus_path_sync(service, "default", NULL, NULL);
    if (!path || g_str_equal(path, "/"))
        return FALSE;

    g_autofree char *password = NULL;
    gsize length;
    if (!g_file_get_contents(credential, &password, &length, NULL) || !length)
        return FALSE;
    g_autoptr(SecretValue) value = secret_value_new(password, length, "text/plain");
    explicit_bzero(password, length);
    GVariant *encoded = secret_service_encode_dbus_secret(service, value);
    if (!encoded)
        return FALSE;
    g_autoptr(GVariant) reply = g_dbus_connection_call_sync(
        bus, owner, "/org/freedesktop/secrets",
        "org.gnome.keyring.InternalUnsupportedGuiltRiddenInterface", "UnlockWithMasterPassword",
        g_variant_new("(o@(oayays))", path, encoded), G_VARIANT_TYPE_UNIT,
        G_DBUS_CALL_FLAGS_NO_AUTO_START, -1, NULL, NULL);
    return reply != NULL;
}

int main(int argc, char **argv) {
    if (argc != 2 || prctl(PR_SET_DUMPABLE, 0) < 0 || !unlock(argv[1])) {
        g_printerr("Default keyring not unlocked; use the normal GNOME prompt.\n");
        return 1;
    }
    return 0;
}
