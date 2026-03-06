importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyAGTp0ik7-k7X0zG-D49Qx8agDN8321Oig',
  appId: '1:234530370627:web:a2bd98cb2fd677ea3e50f6',
  messagingSenderId: '234530370627',
  projectId: 'hawthorn-973e3',
  authDomain: 'hawthorn-973e3.firebaseapp.com',
  storageBucket: 'hawthorn-973e3.firebasestorage.app',
  measurementId: 'G-SDG6L5BP49',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title ?? 'Hawthorne';
  const options = {
    body: payload.notification?.body ?? '',
    icon: '/icons/Icon-192.png',
  };
  return self.registration.showNotification(title, options);
});
