// Simule un second moniteur jusqu'à l'arrêt du programme, pour les essais seulement.
// CGVirtualDisplay n'est pas documenté par Apple : l'app ne s'en sert pas.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@interface CGVirtualDisplayDescriptor : NSObject
@property(retain) dispatch_queue_t queue;
@property(retain) NSString *name;
@property unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property CGSize sizeInMillimeters;
@end

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end

@interface CGVirtualDisplaySettings : NSObject
@property(retain) NSArray<CGVirtualDisplayMode *> *modes;
@property unsigned int hiDPI;
@end

@interface CGVirtualDisplay : NSObject
@property(readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

int main(void) {
    @autoreleasepool {
        CGVirtualDisplayDescriptor *description = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        description.queue = dispatch_get_main_queue();
        description.name = @"Moniteur simulé";
        description.maxPixelsWide = 1280;
        description.maxPixelsHigh = 800;
        description.sizeInMillimeters = CGSizeMake(330, 206);
        description.productID = 0x1234;
        description.vendorID = 0x3456;
        description.serialNum = 1;
        CGVirtualDisplay *moniteur = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:description];
        CGVirtualDisplaySettings *reglages = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        reglages.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1280 height:800 refreshRate:60]];
        if (!moniteur || ![moniteur applySettings:reglages]) {
            fprintf(stderr, "Le moniteur n'a pas pu être simulé.\n");
            return 1;
        }
        CGDirectDisplayID principal = CGMainDisplayID();
        CGDisplayConfigRef configuration;
        CGBeginDisplayConfiguration(&configuration);
        CGConfigureDisplayMirrorOfDisplay(configuration, moniteur.displayID, kCGNullDirectDisplay);
        CGConfigureDisplayOrigin(configuration, moniteur.displayID, (int32_t)CGDisplayPixelsWide(principal), 0);
        CGError erreur = CGCompleteDisplayConfiguration(configuration, kCGConfigureForSession);
        printf("Moniteur simulé %u à droite de %u, code %d\n", moniteur.displayID, principal, erreur);
        fflush(stdout);
        dispatch_main();
    }
}
