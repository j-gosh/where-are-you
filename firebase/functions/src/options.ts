import { setGlobalOptions } from "firebase-functions/v2";

// A cost guard: no function scales past this many instances, however much traffic arrives.
// Each instance handles many requests at once, so this is far more than the app needs.
// Imported first by index.ts, so it applies before any function is defined.
setGlobalOptions({ maxInstances: 10 });
