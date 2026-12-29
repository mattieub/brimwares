/* gpgetest.c: a test of the libgpg-error of brim_libgpg_error.
   Error codes and sources, their strings, errno mapping (the errno of the
   thread on IRIX), the version check, the estream printf (estream is the
   stdio of GnuPG), a lock, a strtokenize and, given the directory of the
   locales as argument, the messages in the locale of the environment
   (French: fr_FR.ISO8859-15).
   Prints "all passed" if all is right, and last "estream: flushed at
   exit", through estream and without a flush: the library, initialized
   when it is loaded (-Wl,-init,gpg_err_init), flushes it at exit. */
#include <stdio.h>
#include <locale.h>
#include <libintl.h>
#include <string.h>
#include <errno.h>
#include <gpg-error.h>

static int failed;

static void
check (int ok, const char *what)
{
  printf ("%s: %s\n", what, ok ? "ok" : "FAILED");
  if (!ok)
    failed = 1;
}

GPGRT_LOCK_DEFINE (the_lock);

int
main (int argc, char **argv)
{
  gpg_error_t err;
  char *s;
  char buf[64];
  const char *v;

  v = gpgrt_check_version (GPG_ERROR_VERSION);
  printf ("version: %s\n", v ? v : "(none)");
  check (v != NULL, "gpgrt_check_version");

  err = gpg_err_make (GPG_ERR_SOURCE_GPG, GPG_ERR_BAD_SIGNATURE);
  check (gpg_err_code (err) == GPG_ERR_BAD_SIGNATURE
	 && gpg_err_source (err) == GPG_ERR_SOURCE_GPG, "gpg_err_make");
  check (!strcmp (gpg_strerror (err), "Bad signature"), "gpg_strerror");
  check (!strcmp (gpg_strsource (err), "GnuPG"), "gpg_strsource");
  check (gpg_strerror_r (err, buf, sizeof buf) == 0
	 && !strcmp (buf, "Bad signature"), "gpg_strerror_r");

  /* errno: ENOENT maps to GPG_ERR_ENOENT, and gpg_err_code_from_syserror
     reads the errno of this thread */
  check (gpg_err_code_from_errno (ENOENT) == GPG_ERR_ENOENT, "code_from_errno");
  errno = EACCES;
  check (gpg_err_code_from_syserror () == GPG_ERR_EACCES, "code_from_syserror");
  check (gpg_err_code_to_errno (GPG_ERR_EINVAL) == EINVAL, "code_to_errno");

  /* %6.2f: the estream printf pads numbers with spaces only, the 0 flag
     is not for floats (on every system) */
  s = gpgrt_bsprintf ("%s %d %6.2f %llx", "abc", -42, 3.14159,
		      (unsigned long long) 0x123456789abcULL);
  printf ("bsprintf: %s\n", s ? s : "(null)");
  check (s && !strcmp (s, "abc -42   3.14 123456789abc"), "gpgrt_bsprintf");
  gpgrt_free (s);

  check (gpgrt_lock_lock (&the_lock) == 0
	 && gpgrt_lock_trylock (&the_lock) != 0
	 && gpgrt_lock_unlock (&the_lock) == 0, "gpgrt_lock");

  {
    gpgrt_strlist_t list = NULL, sl;
    char joined[64] = "";

    sl = gpgrt_strlist_tokenize (&list, "a,b c,d", ",", GPGRT_STRLIST_APPEND);
    for (sl = list; sl; sl = sl->next)
      {
	strcat (joined, "[");
	strcat (joined, sl->d);
	strcat (joined, "]");
      }
    printf ("strlist: %s\n", joined);
    check (!strcmp (joined, "[a][b c][d]"), "gpgrt_strlist_tokenize");
    gpgrt_strlist_free (list);
  }

  /* the translations of the directory given (the stage), through the
     libintl of brim_gettext that libgpg-error uses, in the locale of the
     environment (LC_ALL=fr_FR.ISO8859-15): on IRIX that libintl takes the
     name of the locale from the environment, and from setlocale () only
     whether it is "C" */
  if (argc > 1)
    {
      const char *fr;

      check (setlocale (LC_ALL, "") != NULL, "setlocale");
      bindtextdomain ("libgpg-error", argv[1]);
      fr = gpg_strerror (GPG_ERR_BAD_SIGNATURE);
      printf ("fr: %s\n", fr);
      check (!strcmp (fr, "Mauvaise signature"), "messages in French");
      setlocale (LC_ALL, "C");
    }

  if (failed)
    {
      printf ("FAILED\n");
      return 1;
    }
  printf ("all passed\n");
  /* no flush: the atexit handler of the library must write it */
  gpgrt_printf ("estream: flushed at exit\n");
  return 0;
}
