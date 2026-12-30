/* enchtest.c: check words with the hunspell provider of enchant, as
   AbiWord does: enchtest [-p PREFIX] TAG WORD...
   For each word, prints "ok WORD" or "bad WORD: SUGGESTION, ...". With
   -p, enchant takes its providers from PREFIX/lib32/enchant-2 (a stage
   not installed yet: enchant_set_prefix_dir, enchant built relocatable).
   The broker is freed at the end, which unloads the providers: a
   program that dies after that (exit status other than 0) has a
   destructor left behind by a provider. Part of brim_enchant. */
#include <stdio.h>
#include <string.h>
#include <enchant.h>

static void
describe (const char *const tag, const char *const name,
	  const char *const desc, const char *const file, void *data)
{
	(void) desc;
	(void) data;
	printf ("dict %s: provider %s (%s)\n", tag, name, file);
}

int
main (int argc, char **argv)
{
	EnchantBroker *b;
	EnchantDict *d;
	int i = 1;

	if (argc > 2 && strcmp (argv[1], "-p") == 0) {
		enchant_set_prefix_dir (argv[2]);
		i = 3;
	}
	if (argc - i < 1) {
		fprintf (stderr, "usage: enchtest [-p PREFIX] TAG WORD...\n");
		return 2;
	}
	b = enchant_broker_init ();
	d = enchant_broker_request_dict (b, argv[i]);
	if (d == NULL) {
		const char *e = enchant_broker_get_error (b);
		fprintf (stderr, "enchtest: no dictionary %s: %s\n", argv[i],
			 e ? e : "(no error)");
		enchant_broker_free (b);
		return 1;
	}
	enchant_dict_describe (d, describe, NULL);
	for (i++; i < argc; i++) {
		if (enchant_dict_check (d, argv[i], -1) == 0)
			printf ("ok %s\n", argv[i]);
		else {
			size_t n = 0, k;
			char **s = enchant_dict_suggest (d, argv[i], -1, &n);
			printf ("bad %s:", argv[i]);
			for (k = 0; k < n; k++)
				printf ("%s %s", k ? "," : "", s[k]);
			printf ("\n");
			if (s)
				enchant_dict_free_string_list (d, s);
		}
	}
	enchant_broker_free_dict (b, d);
	enchant_broker_free (b);
	fflush (stdout);
	return 0;
}
