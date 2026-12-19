import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.ofuq.erp',
  appName: 'Ofuq ERP',
  webDir: 'dist',
  server: {
    url: 'https://ofuq-erp.onrender.com',
    cleartext: false
  },
  android: {
    allowMixedContent: false
  }
};

export default config;
