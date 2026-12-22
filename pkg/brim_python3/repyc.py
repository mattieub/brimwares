# repyc.py STAGE: compile again, in checked-hash mode, every .pyc of the
# stage of brim_python3, each at its own optimization level, with the
# name of the installed file in its code. brim_python3 3.15.3-2 was made
# so from the stage of 3.15.3-1, without building Python again; build.sh
# now sets SOURCE_DATE_EPOCH for the install, which makes the same .pyc.
import os, sys, py_compile, importlib.util
stage = os.path.abspath(sys.argv[1])
mode = py_compile.PycInvalidationMode.CHECKED_HASH
n = 0
for d, dirs, files in os.walk(stage):
    dirs.sort()
    if os.path.basename(d) != '__pycache__':
        continue
    for f in sorted(files):
        if not f.endswith('.pyc'):
            continue
        pyc = os.path.join(d, f)
        src = importlib.util.source_from_cache(pyc)
        opt = 2 if '.opt-2.' in f else 1 if '.opt-1.' in f else 0
        py_compile.compile(src, cfile=pyc, dfile=src[len(stage):],
                           doraise=True, optimize=opt, invalidation_mode=mode)
        n += 1
print('repyc: %d .pyc' % n)
