/* gcrypttest.c: a test of the libgcrypt of brim_libgcrypt, by published
   known answers: SHA-256 and SHA3-256 of "abc" (FIPS 180-4, FIPS 202),
   HMAC-SHA-256 (RFC 4231, test case 1), AES-128 (FIPS 197, appendix
   C.1), an Ed25519 signature (RFC 8032, section 7.1, TEST 2: deterministic,
   so the bytes are known) and its verification, a verification that must
   fail on a changed message, and random bytes from the system (/dev/urandom
   on IRIX); and that FIPS mode stays off (locked out without thread-local
   storage, see the patch): asked by the program (GCRYCTL_FORCE_FIPS_MODE,
   refused) and by the system (build.sh runs it with
   LIBGCRYPT_FORCE_FIPS_MODE=1).  Prints "all passed" if all is right. */
#include <stdio.h>
#include <string.h>
#include <gcrypt.h>

static int failed;

static void
check (int ok, const char *what)
{
  printf ("%s: %s\n", what, ok ? "ok" : "FAILED");
  if (!ok)
    failed = 1;
}

static void
tohex (const unsigned char *p, size_t n, char *out)
{
  size_t i;

  for (i = 0; i < n; i++)
    sprintf (out + 2 * i, "%02x", p[i]);
  out[2 * n] = 0;
}

static size_t
fromhex (const char *s, unsigned char *out)
{
  size_t n = 0;
  unsigned int x;

  while (s[0] && s[1] && sscanf (s, "%2x", &x) == 1)
    {
      out[n++] = x;
      s += 2;
    }
  return n;
}

int
main (void)
{
  unsigned char md[64], buf[64], key[32], pk[32], msg[1];
  char hex[257];
  const char *v;
  gcry_cipher_hd_t c;
  gcry_md_hd_t h;
  gcry_sexp_t s_sk, s_pk, s_data, s_sig, s_bad, t1, t2;
  gpg_error_t err;

  /* before the initialization, as the manual says */
  err = gcry_control (GCRYCTL_FORCE_FIPS_MODE, 0);
  check (gpg_err_code (err) == GPG_ERR_NOT_SUPPORTED,
         "GCRYCTL_FORCE_FIPS_MODE refused");
  v = gcry_check_version (GCRYPT_VERSION);
  printf ("version: %s\n", v ? v : "(none)");
  check (v != NULL, "gcry_check_version");
  gcry_control (GCRYCTL_DISABLE_SECMEM, 0);
  gcry_control (GCRYCTL_INITIALIZATION_FINISHED, 0);
  check (!gcry_fips_mode_active (), "FIPS mode off");

  gcry_md_hash_buffer (GCRY_MD_SHA256, md, "abc", 3);
  tohex (md, 32, hex);
  check (!strcmp (hex, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
	 "SHA-256");
  gcry_md_hash_buffer (GCRY_MD_SHA3_256, md, "abc", 3);
  tohex (md, 32, hex);
  check (!strcmp (hex, "3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532"),
	 "SHA3-256");

  memset (key, 0x0b, 20);
  err = gcry_md_open (&h, GCRY_MD_SHA256, GCRY_MD_FLAG_HMAC);
  if (!err)
    err = gcry_md_setkey (h, key, 20);
  if (!err)
    {
      gcry_md_write (h, "Hi There", 8);
      tohex (gcry_md_read (h, 0), 32, hex);
      gcry_md_close (h);
    }
  check (!err && !strcmp (hex, "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"),
	 "HMAC-SHA-256");

  fromhex ("000102030405060708090a0b0c0d0e0f", key);
  fromhex ("00112233445566778899aabbccddeeff", buf);
  err = gcry_cipher_open (&c, GCRY_CIPHER_AES128, GCRY_CIPHER_MODE_ECB, 0);
  if (!err)
    err = gcry_cipher_setkey (c, key, 16);
  if (!err)
    err = gcry_cipher_encrypt (c, buf, 16, NULL, 0);
  tohex (buf, 16, hex);
  check (!err && !strcmp (hex, "69c4e0d86a7b0430d8cdb78070b4c55a"), "AES-128 encrypt");
  if (!err)
    err = gcry_cipher_decrypt (c, buf, 16, NULL, 0);
  tohex (buf, 16, hex);
  check (!err && !strcmp (hex, "00112233445566778899aabbccddeeff"), "AES-128 decrypt");
  gcry_cipher_close (c);

  fromhex ("4ccd089b28ff96da9db6c346ec114e0f5b8a319f35aba624da8cf6ed4fb8a6fb", key);
  fromhex ("3d4017c3e843895a92b70aa74d1b7ebc9c982ccf2ec4968cc0cd55f12af4660c", pk);
  msg[0] = 0x72;
  err = gcry_sexp_build (&s_sk, NULL,
			 "(private-key (ecc (curve \"Ed25519\") (flags eddsa)"
			 " (q %b) (d %b)))", 32, pk, 32, key);
  if (!err)
    err = gcry_sexp_build (&s_pk, NULL,
			   "(public-key (ecc (curve \"Ed25519\") (flags eddsa)"
			   " (q %b)))", 32, pk);
  if (!err)
    err = gcry_sexp_build (&s_data, NULL,
			   "(data (flags eddsa) (hash-algo sha512) (value %b))",
			   1, msg);
  if (!err)
    err = gcry_pk_sign (&s_sig, s_data, s_sk);
  hex[0] = 0;
  if (!err)
    {
      size_t n = 0;
      const char *p;

      t1 = gcry_sexp_find_token (s_sig, "r", 0);
      t2 = gcry_sexp_find_token (s_sig, "s", 0);
      if (t1 && t2)
	{
	  p = gcry_sexp_nth_data (t1, 1, &n);
	  if (p && n == 32)
	    tohex ((const unsigned char *) p, 32, hex);
	  p = gcry_sexp_nth_data (t2, 1, &n);
	  if (p && n == 32)
	    tohex ((const unsigned char *) p, 32, hex + 64);
	}
      gcry_sexp_release (t1);
      gcry_sexp_release (t2);
    }
  printf ("Ed25519 signature: %s\n", err ? gpg_strerror (err) : hex);
  check (!err && !strcmp (hex, "92a009a9f0d4cab8720e820b5f642540a2b27b5416503f8fb3762223ebdb69da"
			  "085ac1e43e15996e458f3613d0f11d8c387b2eaeb4302aeeb00d291612bb0c00"),
	 "Ed25519 sign (RFC 8032)");
  check (!err && !gcry_pk_verify (s_sig, s_data, s_pk), "Ed25519 verify");
  msg[0] = 0x73;
  check (!err && !gcry_sexp_build (&s_bad, NULL,
				   "(data (flags eddsa) (hash-algo sha512) (value %b))",
				   1, msg)
	 && gpg_err_code (gcry_pk_verify (s_sig, s_bad, s_pk)) == GPG_ERR_BAD_SIGNATURE,
	 "Ed25519 verify of a changed message: bad signature");

  memset (buf, 0, sizeof buf);
  gcry_randomize (buf, 32, GCRY_STRONG_RANDOM);
  memset (md, 0, sizeof md);
  gcry_randomize (md, 32, GCRY_STRONG_RANDOM);
  check (memcmp (buf, md, 32) != 0 && memcmp (buf, md + 32, 32) != 0, "gcry_randomize");

  if (failed)
    {
      printf ("FAILED\n");
      return 1;
    }
  printf ("all passed\n");
  return 0;
}
