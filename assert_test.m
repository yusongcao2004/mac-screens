#import <CoreFoundation/CoreFoundation.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

// Manual probe. The offline tests only compile this source.
int main(void) {
    IOPMAssertionID system = kIOPMNullAssertionID;
    IOPMAssertionID display = kIOPMNullAssertionID;
    IOReturn result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep,
        kIOPMAssertionLevelOn, CFSTR("Probe system idle sleep"), &system);
    if (result != kIOReturnSuccess) {
        fprintf(stderr, "system idle sleep assertion failed (0x%x)\n", (unsigned)result);
        return EXIT_FAILURE;
    }
    result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep,
        kIOPMAssertionLevelOn, CFSTR("Probe display idle sleep"), &display);
    if (result != kIOReturnSuccess) {
        fprintf(stderr, "display idle sleep assertion failed (0x%x)\n", (unsigned)result);
        IOPMAssertionRelease(system);
        return EXIT_FAILURE;
    }
    puts("Both idle sleep assertions were granted. Holding them for five seconds.");
    sleep(5);
    IOReturn displayRelease = IOPMAssertionRelease(display);
    IOReturn systemRelease = IOPMAssertionRelease(system);
    if (displayRelease != kIOReturnSuccess || systemRelease != kIOReturnSuccess) {
        fprintf(stderr, "release failed (display 0x%x, system 0x%x)\n",
                (unsigned)displayRelease, (unsigned)systemRelease);
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
