# Backport the build clock for __DATE__ and __TIME__ in libcpp/macro.c.
/^[[:space:]]*time_t tt;$/a\
          const char *epoch = getenv ("SOURCE_DATE_EPOCH");
/tt = time(NULL);/,/tb = localtime (\&tt);/c\
          if (epoch != NULL)\
            {\
              char *end;\
              tt = strtol (epoch, &end, 10);\
              if (*epoch < '0' || *epoch > '9' || *end || errno || tt > 253402300799L)\
                cpp_error (pfile, CPP_DL_ERROR, "invalid SOURCE_DATE_EPOCH");\
              else\
                tb = gmtime (&tt);\
            }\
          else\
            {\
              tt = time (NULL);\
              if (tt != (time_t)-1 || errno == 0)\
                tb = localtime (&tt);\
            }
