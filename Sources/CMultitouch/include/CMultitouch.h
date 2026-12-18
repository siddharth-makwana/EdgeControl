#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H

#include <stdint.h>
#include <CoreFoundation/CoreFoundation.h>

typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
  int32_t frame; double timestamp; int32_t identifier; int32_t state;
  int32_t fingerID; int32_t handID; MTVector normalized; float size;
  int32_t zero1; float angle, majorAxis, minorAxis; MTVector absolute;
  int32_t zero2[2]; float zDensity;
} MTTouch;
typedef void *MTDeviceRef;
typedef int (*MTContactCallbackFunction)(MTDeviceRef, MTTouch *, int, double, int);

CFMutableArrayRef MTDeviceCreateList(void);
void MTRegisterContactFrameCallback(MTDeviceRef, MTContactCallbackFunction);
void MTUnregisterContactFrameCallback(MTDeviceRef, MTContactCallbackFunction);
void MTDeviceStart(MTDeviceRef, int);
void MTDeviceStop(MTDeviceRef);

#endif
