// Stands in for pam_fprintd: says and returns what the real one does. /tmp/finger holds "right" or "wrong"; 10 seconds at most.
#include <security/pam_ext.h>
#include <security/pam_modules.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
int pam_sm_authenticate(pam_handle_t *h, int f, int n, const char **a) {
  char got[8] = "";
  pam_info(h, "Place your right index finger on the fingerprint reader");
  for (int i = 0; i < 100; i++, usleep(100000)) {
    FILE *s = fopen("/tmp/finger", "r");
    if (!s) continue;
    if (!fgets(got, sizeof got, s)) got[0] = 0;
    fclose(s);
    unlink("/tmp/finger");
    if (!strncmp(got, "right", 5)) return PAM_SUCCESS;
    pam_error(h, "Failed to match fingerprint");
    return PAM_MAXTRIES;
  }
  pam_info(h, "Verification timed out");
  return PAM_AUTHINFO_UNAVAIL;
}
int pam_sm_setcred(pam_handle_t *h, int f, int n, const char **a) { return PAM_SUCCESS; }
