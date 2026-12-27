// Simule des moniteurs autour du vrai : un seul à droite, ou trois avec l'argument 3, comme sur un bureau à quatre moniteurs,
// une rangée alignée en bas dont le vrai est à droite, et un moniteur en dessous. Reste actif jusqu'à l'arrêt du programme, pour les essais seulement.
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

static CGVirtualDisplay *simuler(int rang, unsigned int largeur, unsigned int hauteur) {
    CGVirtualDisplayDescriptor *description = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    description.queue = dispatch_get_main_queue();
    description.name = [NSString stringWithFormat:@"Moniteur simulé %d", rang];
    description.maxPixelsWide = largeur;
    description.maxPixelsHigh = hauteur;
    description.sizeInMillimeters = CGSizeMake(largeur * 0.2577, hauteur * 0.2577);
    description.productID = 0x1234 + rang;
    description.vendorID = 0x3456;
    description.serialNum = rang;
    CGVirtualDisplay *moniteur = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:description];
    CGVirtualDisplaySettings *reglages = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    reglages.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:largeur height:hauteur refreshRate:60]];
    return [moniteur applySettings:reglages] ? moniteur : nil;
}

int main(int nombre, char **arguments) {
    @autoreleasepool {
        // Des tailles toutes différentes : une image ne peut pas passer pour celle d'un autre moniteur.
        const unsigned int seul[1][2] = {{1280, 800}}, bureau[3][2] = {{3440, 1440}, {2560, 1440}, {3008, 1692}};
        int voulus = nombre > 1 && atoi(arguments[1]) == 3 ? 3 : 1;
        const unsigned int (*tailles)[2] = voulus == 3 ? bureau : seul;
        CGDirectDisplayID principal = CGMainDisplayID();
        int32_t largeur = (int32_t)CGDisplayPixelsWide(principal);
        int32_t hauteur = (int32_t)CGDisplayPixelsHigh(principal);
        const int32_t aDroite[1][2] = {{largeur, 0}};
        const int32_t autour[3][2] = {{-6000, hauteur - 1440}, {-2560, hauteur - 1440}, {-3774, hauteur}};
        const int32_t (*places)[2] = voulus == 3 ? autour : aDroite;
        NSMutableArray *moniteurs = [NSMutableArray array];
        for (int i = 0; i < voulus; i++) {
            CGVirtualDisplay *moniteur = simuler(i + 1, tailles[i][0], tailles[i][1]);
            if (!moniteur) {
                fprintf(stderr, "Le moniteur %d n'a pas pu être simulé.\n", i + 1);
                return 1;
            }
            [moniteurs addObject:moniteur];
        }
        sleep(1);
        CGDisplayConfigRef configuration;
        CGBeginDisplayConfiguration(&configuration);
        for (int i = 0; i < voulus; i++) {
            CGDirectDisplayID numero = [moniteurs[i] displayID];
            CGConfigureDisplayMirrorOfDisplay(configuration, numero, kCGNullDirectDisplay);
            CGConfigureDisplayOrigin(configuration, numero, places[i][0], places[i][1]);
        }
        CGError erreur = CGCompleteDisplayConfiguration(configuration, kCGConfigureForSession);
        printf("%d moniteurs simulés autour de %u, code %d\n", voulus, principal, erreur);
        fflush(stdout);
        dispatch_main();
    }
}
