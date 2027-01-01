/* The real driver and the real libfprint, with a pretend sensor that replays scans.
 * replay SAVE... -- TRY...      each argument is a touch: PATH/right-index-03 (its pictures are -0.raw to -4.raw) */
#define FP_COMPONENT "replay"
#include "fpi-device.h"
#include "fp-print-private.h"
#include "fpi-log.h"
#include <gusb.h>

static char **touches; static int n_touches, at, pictures, waits, sent, opened;
static guint8 last[2]; static gboolean on;
typedef struct { guint8 *data; gsize len; int ep; } Req;

gboolean g_usb_device_open (GUsbDevice *d, GError **e) { opened++; return TRUE; }
gboolean g_usb_device_close (GUsbDevice *d, GError **e) { opened--; return TRUE; }
gboolean g_usb_device_claim_interface (GUsbDevice *d, gint i, GUsbDeviceClaimInterfaceFlags f, GError **e) { opened += 10; return TRUE; }
gboolean g_usb_device_release_interface (GUsbDevice *d, gint i, GUsbDeviceClaimInterfaceFlags f, GError **e) { opened -= 10; return TRUE; }
gssize g_usb_device_bulk_transfer_finish (GUsbDevice *d, GAsyncResult *r, GError **e) { return g_task_propagate_int (G_TASK (r), e); }

static gboolean answer (gpointer p) {
  g_autoptr(GTask) t = p; Req *q = g_task_get_task_data (t);
  if (g_task_return_error_if_cancelled (t)) return FALSE;
  if (q->ep == 0x82) {
    g_autofree char *f = g_strdup_printf ("%s-%d.raw", touches[at], MIN (pictures, 4)); g_autofree char *b = NULL; gsize n;
    g_assert_true (g_file_get_contents (f, &b, &n, NULL)); g_assert_cmpint (n, ==, q->len); memcpy (q->data, b, n); pictures++;
    g_task_return_int (t, n); return FALSE;
  }
  if (last[0] == 0 && last[1] == 0x0c) { guint8 s[] = {79, 0, 79, 0}; memcpy (q->data, s, 4); g_task_return_int (t, 4); return FALSE; }
  if (last[0] == 0x40 && last[1] == 0x3f && on) { q->data[0] = 0x55; g_task_return_int (t, 1); if (++waits >= 7) on = FALSE; return FALSE; }
  g_task_return_new_error (t, G_USB_DEVICE_ERROR, G_USB_DEVICE_ERROR_TIMED_OUT, "timed out"); return FALSE;
}
static void cancelled (GCancellable *c, gpointer t) { }
static gboolean poll (gpointer p) {   /* nobody has touched yet */
  GTask *t = p; if (g_cancellable_is_cancelled (g_task_get_cancellable (t))) { answer (t); return FALSE; }
  if (at + 1 < n_touches) { at++; on = TRUE; pictures = waits = 0; answer (t); return FALSE; }
  return TRUE;
}
void g_usb_device_bulk_transfer_async (GUsbDevice *d, guint8 ep, guint8 *data, gsize len, guint timeout, GCancellable *c, GAsyncReadyCallback cb, gpointer u) {
  GTask *t = g_task_new (NULL, c, cb, u); Req *q = g_new0 (Req, 1); q->data = data; q->len = len; q->ep = ep; g_task_set_task_data (t, q, g_free); (void) cancelled;
  if (!(ep & 0x80)) { memcpy (last, data, 2); sent++; g_task_return_int (t, len); g_object_unref (t); return; }
  if (ep == 0x83 && last[0] == 0x40 && last[1] == 0x3f && !on && timeout == 0) { g_timeout_add (5, poll, t); return; }
  g_timeout_add (on || ep == 0x82 || last[1] == 0x0c ? 0 : MIN (timeout, 20), answer, t);
}
static int stages, retries;
static void progress (FpDevice *d, gint n, FpPrint *p, gpointer u, GError *e) { if (e) retries++; stages = n; }
static gboolean stop (gpointer c) { g_cancellable_cancel (c); return FALSE; }

extern GType fpi_device_elan_touch_get_type (void);
int main (int argc, char **argv) {
  int split = 1; g_autoptr(GError) e = NULL; FpPrint *made = NULL; GPtrArray *all = g_ptr_array_new ();
  while (split < argc && !g_str_equal (argv[split], "--")) split++;
  FpDevice *dev = g_object_new (fpi_device_elan_touch_get_type (), NULL);
  g_assert_true (fp_device_open_sync (dev, NULL, &e)); g_assert_no_error (e);
  touches = argv + 1; n_touches = split - 1; at = -1;
  made = fp_device_enroll_sync (dev, fp_print_new (dev), NULL, progress, NULL, &e); g_assert_no_error (e); g_assert_nonnull (made);
  g_print ("saved: %d stages, %d retries, %d touches used\n", stages, retries, at + 1);
  /* through a file, as the service keeps it */
  g_autofree guchar *raw = NULL; gsize len; g_assert_true (fp_print_serialize (made, &raw, &len, &e)); g_autoptr(FpPrint) print = fp_print_deserialize (raw, len, &e); g_assert_no_error (e);
  g_print ("on disk: %zu KB\n", len / 1024); g_ptr_array_add (all, print);
  touches = argv + split + 1; n_touches = argc - split - 1; at = -1; int yes = 0, no = 0, again = 0, same = 0;
  gint64 slow = 0;
  for (int i = 0; i < n_touches; i++) {
    gboolean m = FALSE; gint64 t0 = g_get_monotonic_time (); g_clear_error (&e); on = FALSE;
    if (!fp_device_verify_sync (dev, print, NULL, NULL, NULL, &m, NULL, &e)) { g_assert_true (e->domain == FP_DEVICE_RETRY); again++; } else if (m) yes++; else no++;
    slow = MAX (slow, g_get_monotonic_time () - t0); g_print ("%s", e ? "?" : m ? "Y" : "n");
    FpPrint *who = NULL; at--; g_clear_error (&e); on = FALSE; g_assert_cmpint (at, ==, i - 1);
    fp_device_identify_sync (dev, all, NULL, NULL, NULL, &who, NULL, &e); same += (who != NULL) == m; g_clear_object (&who);
  }
  g_print ("\nverify: %d yes, %d no, %d try again; identify agrees %d/%d; slowest %.0f ms\n", yes, no, again, same, n_touches, slow / 1e3);
  /* giving up while nobody touches, then closing */
  g_autoptr(GCancellable) c = g_cancellable_new (); g_clear_error (&e); g_timeout_add (50, stop, c); on = FALSE;
  g_assert_false (fp_device_verify_sync (dev, print, c, NULL, NULL, NULL, NULL, &e)); g_assert_error (e, G_IO_ERROR, G_IO_ERROR_CANCELLED); g_clear_error (&e);
  g_assert_cmpint (last[1], ==, 0x0b);   /* the sensor was told to stop */
  g_clear_object (&made);
  g_assert_true (fp_device_close_sync (dev, NULL, &e)); g_assert_cmpint (opened, ==, 0); g_print ("cancel and close: ok\n"); g_object_unref (dev); g_ptr_array_unref (all); return 0;
}
