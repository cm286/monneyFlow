import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
export default defineConfig({plugins:[react(),VitePWA({registerType:'autoUpdate',includeAssets:[],manifest:{name:'MoneyFlow',short_name:'MoneyFlow',description:'Quản lý tài chính cá nhân',theme_color:'#0B2545',background_color:'#F5F7FB',display:'standalone',start_url:'/',icons:[{src:'/icon.svg',sizes:'any',type:'image/svg+xml',purpose:'any maskable'}]}})],server:{port:5173},build:{sourcemap:false}});
