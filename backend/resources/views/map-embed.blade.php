<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<title>EcoMap — mapa</title>
<style>
  html, body, #map { height: 100%; margin: 0; padding: 0; background: #E1FFC9; }
  #message { position: absolute; inset: 0; display: none; align-items: center; justify-content: center;
    font: 15px Roboto, Arial, sans-serif; color: #191919; text-align: center; padding: 24px; }
</style>
</head>
<body>
<div id="map"></div>
<div id="message"></div>
<script nonce="{{ $nonce }}">
/*
 * Ponte entre o app (WebView2) e a Maps JavaScript API.
 * App -> página: init, setMarkers, moveCamera, setPin, clearPin, setUserLocation,
 * setRoute, fitPoints.
 * Página -> app: ready, cameraIdle, markerTap, mapTap, pinMoved, error.
 * A página não guarda nem envia dados para outro lugar além do app hospedeiro.
 */
(function () {
  'use strict';
  var map = null, markers = {}, pin = null, userDot = null, routeLine = null, pending = [];
  var host = window.chrome && window.chrome.webview;

  function send(msg) { if (host) host.postMessage(msg); }
  function showMessage(text) {
    var el = document.getElementById('message');
    el.textContent = text; el.style.display = 'flex';
  }

  function pinSvg(color, size) {
    var s = size || 40;
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' + s + '" height="' + s * 1.3 + '" viewBox="0 0 40 52">' +
      '<path d="M20 51C20 51 37 31 37 19A17 17 0 1 0 3 19C3 31 20 51 20 51Z" fill="' + color + '" stroke="#000" stroke-width="2"/>' +
      '<circle cx="20" cy="19" r="7" fill="#FFCE93" stroke="#000" stroke-width="1.5"/></svg>';
    return { url: 'data:image/svg+xml;charset=UTF-8,' + encodeURIComponent(svg),
      scaledSize: new google.maps.Size(s, s * 1.3), anchor: new google.maps.Point(s / 2, s * 1.3) };
  }

  function validColor(c) { return /^#[0-9A-Fa-f]{6}$/.test(c) ? c : '#005909'; }
  function num(v) { var n = Number(v); return isFinite(n) ? n : null; }

  function handle(msg) {
    if (!msg || typeof msg !== 'object') return;
    if (!map && msg.type !== 'init') { pending.push(msg); return; }
    switch (msg.type) {
      case 'init': init(msg); break;
      case 'setMarkers': setMarkers(msg.markers || []); break;
      case 'moveCamera':
        if (num(msg.lat) !== null && num(msg.lng) !== null) map.panTo({ lat: num(msg.lat), lng: num(msg.lng) });
        if (num(msg.zoom) !== null) map.setZoom(num(msg.zoom));
        break;
      case 'setPin': setPin(msg); break;
      case 'clearPin': if (pin) { pin.setMap(null); pin = null; } break;
      case 'setUserLocation': setUserLocation(msg); break;
      case 'setRoute': setRoute(msg); break;
      case 'fitPoints': fitPoints(msg); break;
    }
  }

  function init(msg) {
    if (map) return;
    map = new google.maps.Map(document.getElementById('map'), {
      center: { lat: num(msg.lat) || 0, lng: num(msg.lng) || 0 },
      zoom: num(msg.zoom) || 15,
      disableDefaultUI: true,
      zoomControl: true,
      clickableIcons: false,
      gestureHandling: 'greedy',
      styles: [{ featureType: 'poi.business', stylers: [{ visibility: 'off' }] }]
    });
    map.addListener('idle', function () {
      var b = map.getBounds(); if (!b) return;
      var c = map.getCenter();
      send({ type: 'cameraIdle', zoom: map.getZoom(),
        center: { lat: c.lat(), lng: c.lng() },
        bounds: { south: b.getSouthWest().lat(), west: b.getSouthWest().lng(),
                  north: b.getNorthEast().lat(), east: b.getNorthEast().lng() } });
    });
    map.addListener('click', function (e) { send({ type: 'mapTap', lat: e.latLng.lat(), lng: e.latLng.lng() }); });
    var queued = pending; pending = [];
    queued.forEach(handle);
  }

  function setMarkers(list) {
    var keep = {};
    list.forEach(function (m) {
      var lat = num(m.lat), lng = num(m.lng);
      if (lat === null || lng === null || typeof m.id !== 'string') return;
      keep[m.id] = true;
      var icon = pinSvg(m.muted ? '#9E9E9E' : validColor(m.color), m.muted ? 30 : 40);
      if (markers[m.id]) { markers[m.id].setPosition({ lat: lat, lng: lng }); markers[m.id].setIcon(icon); return; }
      var marker = new google.maps.Marker({ position: { lat: lat, lng: lng }, map: map, icon: icon,
        title: typeof m.title === 'string' ? m.title.slice(0, 150) : '' });
      marker.addListener('click', function () { send({ type: 'markerTap', id: m.id }); });
      markers[m.id] = marker;
    });
    Object.keys(markers).forEach(function (id) { if (!keep[id]) { markers[id].setMap(null); delete markers[id]; } });
  }

  function setPin(msg) {
    var pos = { lat: num(msg.lat), lng: num(msg.lng) };
    if (pos.lat === null || pos.lng === null) return;
    if (!pin) {
      pin = new google.maps.Marker({ position: pos, map: map, draggable: !!msg.draggable, zIndex: 1000,
        icon: pinSvg(validColor(msg.color || '#005909'), 46) });
      pin.addListener('dragend', function () {
        var p = pin.getPosition(); send({ type: 'pinMoved', lat: p.lat(), lng: p.lng() });
      });
    } else {
      pin.setPosition(pos); pin.setDraggable(!!msg.draggable);
    }
  }

  function setUserLocation(msg) {
    var pos = { lat: num(msg.lat), lng: num(msg.lng) };
    if (pos.lat === null || pos.lng === null) return;
    if (!userDot) {
      userDot = new google.maps.Marker({ position: pos, map: map, zIndex: 900, clickable: false,
        icon: { path: google.maps.SymbolPath.CIRCLE, scale: 8, fillColor: '#0596FF', fillOpacity: 1, strokeColor: '#FFFFFF', strokeWeight: 3 } });
    } else { userDot.setPosition(pos); }
  }

  function toPath(list) {
    return (Array.isArray(list) ? list : [])
      .map(function (p) { return { lat: num(p.lat), lng: num(p.lng) }; })
      .filter(function (p) { return p.lat !== null && p.lng !== null; });
  }

  function setRoute(msg) {
    if (routeLine) { routeLine.setMap(null); routeLine = null; }
    var path = toPath(msg.points);
    if (path.length) {
      routeLine = new google.maps.Polyline({ path: path, map: map,
        strokeColor: validColor(msg.color), strokeWeight: 6 });
    }
  }

  function fitPoints(msg) {
    var path = toPath(msg.points);
    if (!path.length) return;
    var bounds = new google.maps.LatLngBounds();
    path.forEach(function (p) { bounds.extend(p); });
    map.fitBounds(bounds, msg.padding || 48);
  }

  if (host) host.addEventListener('message', function (e) { handle(e.data); });

  window.ecomapMapLoaded = function () { send({ type: 'ready' }); };
  window.gm_authFailure = function () {
    showMessage('O mapa não pôde ser carregado. Confira a chave da Maps JavaScript API.');
    send({ type: 'error', message: 'auth_failure' });
  };

  @if ($key)
  var s = document.createElement('script');
  s.nonce = '{{ $nonce }}';
  s.async = true;
  s.src = 'https://maps.googleapis.com/maps/api/js?key={{ urlencode($key) }}&language=pt-BR&region=BR&callback=ecomapMapLoaded&loading=async';
  s.onerror = function () { showMessage('Sem conexão com o mapa. Confira sua rede.'); send({ type: 'error', message: 'load_failed' }); };
  document.head.appendChild(s);
  @else
  showMessage('Mapa indisponível: a chave da Maps JavaScript API não foi configurada no servidor.');
  send({ type: 'error', message: 'missing_key' });
  @endif
})();
</script>
</body>
</html>
