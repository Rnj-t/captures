// Ajoute un second écran Retina virtuel, à gauche du principal et plus haut, couvert de points tirés au hasard :
// une image décalée d'un seul pixel ne ressemble plus à l'originale. L'écran disparaît quand l'outil s'arrête.
// Pour les essais seulement : CGVirtualDisplay n'est pas une fonction publique de macOS. L'app ne s'en sert pas.
// Usage : ecran <largeur> <hauteur>, en points. Affiche « x y largeur hauteur échelle », depuis le haut à gauche.
#import <AppKit/AppKit.h>

@protocol Virtuel
- (id)initWithWidth:(unsigned)largeur height:(unsigned)hauteur refreshRate:(double)frequence;
- (id)initWithDescriptor:(id)description;
- (BOOL)applySettings:(id)reglages;
- (CGDirectDisplayID)displayID;
@end

static void arreter(NSString *texte) { fprintf(stderr, "%s\n", texte.UTF8String); exit(1); }

@interface Points : NSView
@end
@implementation Points
- (void)drawRect:(NSRect)zone {
    NSSize pixels = [self convertSizeToBacking:self.bounds.size];
    NSInteger l = pixels.width, h = pixels.height;
    NSBitmapImageRep *image = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:l pixelsHigh:h bitsPerSample:8
        samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:l * 4 bitsPerPixel:32];
    srandom(4); // Toujours les mêmes points.
    uint32_t *points = (uint32_t *)image.bitmapData;
    for (NSInteger i = 0; i < l * h; i++) points[i] = random() & 1 ? 0xFFFFFFFF : 0xFF000000;
    CGContextRef contexte = NSGraphicsContext.currentContext.CGContext;
    CGContextSetInterpolationQuality(contexte, kCGInterpolationNone);
    CGContextDrawImage(contexte, self.bounds, image.CGImage);
}
@end

int main(int nombre, char **options) {
    @autoreleasepool {
        if (nombre < 3) arreter(@"Usage : ecran <largeur> <hauteur>");
        unsigned largeur = atoi(options[1]), hauteur = atoi(options[2]);
        [NSApplication sharedApplication];
        NSApp.activationPolicy = NSApplicationActivationPolicyAccessory;
        Class Description = NSClassFromString(@"CGVirtualDisplayDescriptor"), Reglages = NSClassFromString(@"CGVirtualDisplaySettings");
        Class Mode = NSClassFromString(@"CGVirtualDisplayMode"), Ecran = NSClassFromString(@"CGVirtualDisplay");
        if (!Description || !Reglages || !Mode || !Ecran) arreter(@"Écran virtuel absent de ce macOS");

        NSObject *description = [Description new];
        [description setValue:dispatch_get_main_queue() forKey:@"queue"];
        [description setValue:@"Essai Retina" forKey:@"name"];
        [description setValue:@(largeur * 2) forKey:@"maxPixelsWide"];
        [description setValue:@(hauteur * 2) forKey:@"maxPixelsHigh"];
        [description setValue:[NSValue valueWithSize:NSMakeSize(largeur * 0.2, hauteur * 0.2)] forKey:@"sizeInMillimeters"];
        [description setValue:@0x1234 forKey:@"vendorID"];
        [description setValue:@0x5678 forKey:@"productID"];
        [description setValue:@1 forKey:@"serialNum"];
        static id virtuel; // Gardé : le libérer retire l'écran.
        virtuel = [(id<Virtuel>)[Ecran alloc] initWithDescriptor:description];
        if (!virtuel) arreter(@"Écran virtuel refusé");
        NSObject *reglages = [Reglages new];
        [reglages setValue:@1 forKey:@"hiDPI"];
        [reglages setValue:@[[(id<Virtuel>)[Mode alloc] initWithWidth:largeur height:hauteur refreshRate:60]] forKey:@"modes"];
        if (![(id<Virtuel>)virtuel applySettings:reglages]) arreter(@"Réglages de l'écran virtuel refusés");
        CGDirectDisplayID numero = [(id<Virtuel>)virtuel displayID];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            CGDisplayConfigRef changement;
            CGBeginDisplayConfiguration(&changement);
            CGConfigureDisplayOrigin(changement, numero, -(int)largeur, -200);
            if (CGCompleteDisplayConfiguration(changement, kCGConfigureForSession) != kCGErrorSuccess) arreter(@"Écran virtuel non placé");
        });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            NSScreen *ecran = nil;
            for (NSScreen *un in NSScreen.screens)
                if ([un.deviceDescription[@"NSScreenNumber"] unsignedIntValue] == numero) ecran = un;
            if (!ecran) arreter(@"Écran virtuel absent de la liste");
            static NSWindow *fenetre;
            fenetre = [[NSWindow alloc] initWithContentRect:ecran.frame styleMask:NSWindowStyleMaskBorderless
                backing:NSBackingStoreBuffered defer:NO];
            fenetre.contentView = [Points new];
            [fenetre setFrame:ecran.frame display:YES];
            [fenetre orderFrontRegardless];
            CGRect cadre = CGDisplayBounds(numero);
            printf("%.0f %.0f %.0f %.0f %.0f\n", cadre.origin.x, cadre.origin.y, cadre.size.width, cadre.size.height, ecran.backingScaleFactor);
            fflush(stdout);
        });
        [NSApp run];
    }
}
