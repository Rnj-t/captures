import { Composition } from "remotion";
import { Film } from "./Film";
import { DUREE } from "./outils";

export const Racine: React.FC = () => (
  <Composition id="Captures" component={Film} durationInFrames={DUREE * 60} fps={60} width={1920} height={1080} />
);
