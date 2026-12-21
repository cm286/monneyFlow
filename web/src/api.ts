export const API_BASE = (import.meta.env.VITE_API_URL || 'http://127.0.0.1:8000').replace(/\/$/, '');
export type TxType='income'|'expense'|'transfer'|'refund'|'adjustment';
export interface Account {id:string;name:string;bank_name:string;account_number:string;type:string;opening_balance:string;balance:string;sync_enabled:boolean;connection_status:string;last_synced_at:string|null}
export interface SepayConfig {has_api_token:boolean;api_token_masked:string;has_webhook_key:boolean;webhook_key_masked:string;webhook_url:string}
export interface SepaySyncResult {imported:number;skipped:number;accounts_synced:number;message:string}
export interface SyncLog {id:string;bank_account_id:string;account_name:string;started_at:string;status:string;imported:number;error_message:string}
export interface Category {id:string;kind:'income'|'expense';name:string;icon:string;color:string;is_system:boolean}
export interface TransactionRule {id:string;pattern:string;kind:'income'|'expense';category_id:string;category_name:string;category_color:string;priority:number;updated_existing?:number}
export interface Transaction {id:string;type:TxType;amount:string;description:string;note:string;transaction_date:string;bank_account_id:string;account_name:string;transfer_account_id:string|null;category_id:string|null;category_name:string|null;category_icon:string|null;category_color:string|null;source:string;status:string}
export interface Dashboard {income:string;expense:string;total_balance:string;remaining:string;recent:Transaction[];[key:string]:any}
export class ApiError extends Error {constructor(public status:number,message:string){super(message)}}
export async function api<T>(path:string,options:RequestInit={}) : Promise<T> {
 const token=localStorage.getItem('mf_token'); const headers=new Headers(options.headers);
 if(options.body && !(options.body instanceof FormData)) headers.set('Content-Type','application/json');
 if(token) headers.set('Authorization',`Bearer ${token}`);
 let response:Response;
 try {response=await fetch(`${API_BASE}/api/v1${path}`,{...options,headers});} catch {throw new ApiError(0,`Không thể kết nối API tại ${API_BASE}. Hãy kiểm tra backend và CORS.`)}
 if(!response.ok){let message=`Yêu cầu thất bại (${response.status})`;try{const data=await response.json();message=typeof data.detail==='string'?data.detail:message}catch{};throw new ApiError(response.status,message)}
 if(response.status===204)return undefined as T; return response.json();
}
export const money=(v:string|number|undefined)=>new Intl.NumberFormat('vi-VN',{style:'currency',currency:'VND',maximumFractionDigits:0}).format(Number(v||0));
export const dateText=(v:string)=>new Intl.DateTimeFormat('vi-VN',{day:'2-digit',month:'2-digit',year:'numeric'}).format(new Date(v));
export const dateTime=(v:string)=>new Intl.DateTimeFormat('vi-VN',{hour:'2-digit',minute:'2-digit',day:'2-digit',month:'2-digit'}).format(new Date(v));
