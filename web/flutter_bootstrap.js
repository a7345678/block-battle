{{flutter_js}}
{{flutter_build_config}}

const engineLoading = _flutter.loader.load({
  config: {canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href},
  onEntrypointLoaded: async (initializer) => {
    try {
      const engine = await initializer.initializeEngine();
      if (typeof gameEngineReady === 'function') {
        gameEngineReady(() => engine.runApp());
      } else {
        // Older cached launch pages start the app as soon as the engine is ready.
        await engine.runApp();
      }
    } catch (error) {
      reportLoadError('游戏引擎初始化失败，请重新加载。', true);
      console.error(error);
    }
  },
});

function reportEngineDownloadError(error) {
  reportLoadError('游戏资源下载失败，请重新加载。', true);
  console.error(error);
}

engineLoading.catch(reportEngineDownloadError);
window.flutterCanvasKitLoaded?.catch(reportEngineDownloadError);
