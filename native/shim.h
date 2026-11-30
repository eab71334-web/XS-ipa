// zsign calls system()/popen()/fork() in code paths we never use (we sign a folder directly).
// The iOS SDK marks them unavailable, which breaks compilation, so lift that restriction.
#include <Availability.h>
#ifdef __IOS_PROHIBITED
#undef __IOS_PROHIBITED
#endif
#define __IOS_PROHIBITED
