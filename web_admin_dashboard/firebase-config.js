// Firebase Configuration
const firebaseConfig = {
    apiKey: "AIzaSyA0CmhhdbrEwgzQ7OZH5iSrcSdFdZnJAu8",
    authDomain: "first-project-cd1e4.firebaseapp.com",
    projectId: "first-project-cd1e4",
    storageBucket: "first-project-cd1e4.firebasestorage.app",
    messagingSenderId: "303156446991",
    appId: "1:303156446991:web:4a0b91704126b8a141a07a",
    measurementId: "G-BD27B76588"
};

// Initialize Firebase
firebase.initializeApp(firebaseConfig);
const auth = firebase.auth();
const db = firebase.firestore();
const functions = firebase.functions();
const storage = firebase.storage();
