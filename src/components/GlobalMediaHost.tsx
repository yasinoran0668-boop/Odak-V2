import React, { useEffect, useRef } from 'react';
import { mediaController } from '../lib/mediaController';

/**
 * Persistent offscreen host for the YouTube IFrame player & Spotify Web Playback SDK
 * so audio/video playback continues smoothly when switching tabs or Pano layouts.
 */
export const GlobalMediaHost: React.FC = () => {
  const ytRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    mediaController.init();
    mediaController.mountYoutubeContainer(ytRef.current);
    return () => {
      mediaController.mountYoutubeContainer(null);
    };
  }, []);

  return (
    <div
      ref={ytRef}
      aria-hidden="true"
      style={{
        position: 'fixed',
        left: -9999,
        top: -9999,
        width: 240,
        height: 135,
        opacity: 0,
        pointerEvents: 'none',
        overflow: 'hidden',
      }}
    />
  );
};
