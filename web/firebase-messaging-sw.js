importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: "AIzaSyCgT5mGXe4aLyGQvclhoCQyIMWROgiMrDI",
  authDomain: "applicion-39df6.firebaseapp.com",
  projectId: "applicion-39df6",
  storageBucket: "applicion-39df6.firebasestorage.app",
  messagingSenderId: "1053534100498",
  appId: "1:1053534100498:web:33090b1aafca57139d8ccb",
});

const messaging = firebase.messaging();