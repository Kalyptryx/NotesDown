"use strict";

const CACHE_NAME = "notizraum-app-v55";
const APP_ROOT = new URL("./", self.location.href);
const APP_SHELL = [
  "./",
  "./index.html",
  "./manifest.webmanifest",
  "./icons/icon-180.png",
  "./icons/icon-192.png",
  "./icons/icon-512.png"
];

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys
          .filter(key => key.startsWith("notizraum-app-") && key !== CACHE_NAME)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", event => {
  const request = event.request;
  const requestURL = new URL(request.url);
  if (
    request.method !== "GET"
    || requestURL.origin !== self.location.origin
    || !requestURL.pathname.startsWith(APP_ROOT.pathname)
  ) {
    return;
  }

  if (request.mode === "navigate") {
    event.respondWith(
      caches.match(request).then(cached => {
        if (cached) return cached;
        return caches.match(new URL("index.html", APP_ROOT).href).then(shell => {
          if (shell) return shell;
          return fetch(request);
        });
      })
    );
    event.waitUntil(
      fetch(request)
        .then(response => {
          if (response.ok) {
            return caches.open(CACHE_NAME)
              .then(cache => cache.put(request, response.clone()));
          }
        })
        .catch(() => undefined)
    );
    return;
  }

  event.respondWith(
    caches.match(request).then(cached => {
      if (cached) return cached;
      return fetch(request).then(response => {
        if (response.ok) {
          event.waitUntil(
            caches.open(CACHE_NAME)
              .then(cache => cache.put(request, response.clone()))
          );
        }
        return response;
      });
    })
  );
});
