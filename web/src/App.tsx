import {useEffect,useMemo,useState} from 'react';import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';import {NavLink,useLocation,useNavigate} from 'react-router-dom';import {z} from 'zod';import {useForm} from 'react-hook-form';import {zodResolver} from '@hookform/resolvers/zod';import {Area,AreaChart,CartesianGrid,ResponsiveContainer,Tooltip,XAxis,YAxis,PieChart,Pie,Cell} from 'recharts';import {Activity,ArrowDownLeft,ArrowLeftRight,ArrowUpRight,BarChart3,CalendarDays,ChevronDown,CircleHelp,Cloud,FileDown,Home,LogOut,Menu,Moon,Plus,RefreshCw,Search,Settings,ShieldCheck,Sun,Tags,Trash2,Wallet,X,Target,TrendingUp,Landmark} from 'lucide-react';
import {api, money,dateText,dateTime, type Account,type Category,type TransactionRule,type Transaction,type Dashboard,type TxType,type SepayConfig,type SepaySyncResult,type SyncLog,API_BASE} from './api';
const nav=[['/','Tổng quan',Home],['/transactions','Giao dịch',ArrowLeftRight],['/categories','Danh mục',Tags],['/budgets','Ngân sách',Target],['/reports','Báo cáo',BarChart3],['/accounts','Tài khoản',Wallet],['/settings','Cài đặt',Settings]] as const;
const txLabels:Record<string,string>={income:'Thu nhập',expense:'Chi tiêu',transfer:'Chuyển khoản',refund:'Hoàn tiền',adjustment:'Điều chỉnh'};
function App(){const [token,setToken]=useState(localStorage.getItem('mf_token'));const [dark,setDark]=useState(localStorage.getItem('mf_dark')==='1');const [menu,setMenu]=useState(false);const [add,setAdd]=useState(false);const [toast,setToast]=useState('');const loc=useLocation();const qc=useQueryClient();const navigate=useNavigate();
 useEffect(()=>{document.documentElement.classList.toggle('dark',dark);localStorage.setItem('mf_dark',dark?'1':'0')},[dark]);useEffect(()=>{if(toast){const t=setTimeout(()=>setToast(''),3500);return()=>clearTimeout(t)}},[toast]);
 const logout=()=>{localStorage.removeItem('mf_token');setToken(null);qc.clear()};
 if(!token)return <Auth onSuccess={t=>{localStorage.setItem('mf_token',t);setToken(t)}}/>;
 const title=nav.find(n=>n[0]===loc.pathname)?.[1]||'MoneyFlow';
 return <div className="app-shell"><aside className={`sidebar ${menu?'sidebar-open':''}`}><div className="brand"><div className="brand-icon">M</div><div><b>MoneyFlow</b><small>PERSONAL FINANCE</small></div><button className="icon-btn mobile-only" onClick={()=>setMenu(false)}><X size={19}/></button></div><div className="nav-label">KHÔNG GIAN CỦA BẠN</div><nav>{nav.map(([to,label,Icon])=><NavLink key={to} to={to} end={to==='/'} onClick={()=>setMenu(false)} className={({isActive})=>`nav-link ${isActive?'active':''}`}><Icon size={18}/><span>{label}</span></NavLink>)}</nav><div className="sidebar-bottom"><div className="secure"><ShieldCheck size={17}/><span><b>Dữ liệu riêng tư</b><small>Kết nối bảo mật qua API</small></span></div><button className="nav-link" onClick={logout}><LogOut size={18}/>Đăng xuất</button></div></aside>{menu&&<div className="scrim" onClick={()=>setMenu(false)}/>}
 <main className="main"><header className="topbar"><button className="icon-btn mobile-only" onClick={()=>setMenu(true)}><Menu/></button><div><div className="crumb">KHÔNG GIAN CÁ NHÂN / <b>{title.toUpperCase()}</b></div><h1>{title}</h1></div><div className="top-actions"><span className="api-status"><i/> API nội bộ</span><button className="icon-btn" title="Đổi giao diện" onClick={()=>setDark(!dark)}>{dark?<Sun size={19}/>:<Moon size={19}/>}</button><button className="avatar" title="Tài khoản">M</button></div></header>
 <div className="page"><RoutesContent add={()=>setAdd(true)} toast={setToast} logout={logout}/></div></main><button className="fab" onClick={()=>setAdd(true)} aria-label="Thêm giao dịch"><Plus/></button><nav className="mobile-nav">{nav.slice(0,5).map(([to,label,Icon])=><NavLink key={to} to={to} end={to==='/'}><Icon size={19}/><small>{label}</small></NavLink>)}</nav>
 {add&&<TransactionSheet close={()=>setAdd(false)} done={()=>{setAdd(false);qc.invalidateQueries();setToast('Đã lưu giao dịch')}}/>}{toast&&<div className="toast"><Activity size={17}/>{toast}</div>}</div>
}
function Auth({onSuccess}:{onSuccess:(t:string)=>void}){const [mode,setMode]=useState<'login'|'register'>('login');const [error,setError]=useState('');const [loading,setLoading]=useState(false);const [name,setName]=useState('');const [email,setEmail]=useState('');const [password,setPassword]=useState('');async function submit(e:React.FormEvent){e.preventDefault();setError('');setLoading(true);try{const r=await api<{access_token:string}>(`/auth/${mode}`,{method:'POST',body:JSON.stringify({email,password,...(mode==='register'?{display_name:name}:{})})});onSuccess(r.access_token)}catch(x:any){setError(x.message)}finally{setLoading(false)}}return <div className="auth-wrap"><div className="auth-card"><div className="brand auth-brand"><div className="brand-icon">M</div><div><b>MoneyFlow</b><small>PERSONAL FINANCE</small></div></div><div className="eyebrow">QUẢN LÝ TÀI CHÍNH THÔNG MINH</div><h1>{mode==='login'?'Chào mừng trở lại':'Tạo tài khoản mới'}</h1><p className="muted">Kiểm soát dòng tiền, làm chủ tương lai của bạn.</p><form onSubmit={submit}>{mode==='register'&&<label>Họ và tên<input value={name} onChange={e=>setName(e.target.value)} placeholder="Tên của bạn"/></label>}<label>Email<input type="email" required value={email} onChange={e=>setEmail(e.target.value)} placeholder="you@example.com"/></label><label>Mật khẩu<input type="password" minLength={8} required value={password} onChange={e=>setPassword(e.target.value)} placeholder="Tối thiểu 8 ký tự"/></label>{error&&<div className="error-box">{error}</div>}<button className="primary-btn full" disabled={loading}>{loading?'Đang xử lý...':mode==='login'?'Đăng nhập':'Tạo tài khoản'}</button></form><p className="auth-switch">{mode==='login'?'Chưa có tài khoản?':'Đã có tài khoản?'} <button onClick={()=>{setMode(mode==='login'?'register':'login');setError('')}}>{mode==='login'?'Đăng ký':'Đăng nhập'}</button></p><div className="auth-foot"><ShieldCheck size={15}/> Kết nối trực tiếp tới backend MoneyFlow của bạn</div></div></div>}
function RoutesContent({add,toast,logout}:{add:()=>void;toast:(s:string)=>void;logout:()=>void}){const loc=useLocation();if(loc.pathname==='/')return <DashboardPage add={add}/>;if(loc.pathname==='/transactions')return <TransactionsPage add={add}/>;if(loc.pathname==='/categories')return <CategoriesPage toast={toast}/>;if(loc.pathname==='/budgets')return <BudgetsPage toast={toast}/>;if(loc.pathname==='/reports')return <ReportsPage/>;if(loc.pathname==='/accounts')return <AccountsPage toast={toast}/>;return <SettingsPage toast={toast} logout={logout}/>}
function useData<T>(key:string,path:string,interval=0){return useQuery({queryKey:[key],queryFn:()=>api<T>(path),refetchInterval:interval||false})}
function Loading(){return <div className="loading"><span className="spinner"/>Đang tải dữ liệu...</div>};function ErrorState({message,retry}:{message:string;retry:()=>void}){return <div className="error-state"><CircleHelp size={26}/><b>Chưa thể tải dữ liệu</b><span>{message}</span><button className="secondary-btn" onClick={retry}><RefreshCw size={15}/> Thử lại</button></div>};function Empty({text}:{text:string}){return <div className="empty"><div className="empty-icon"><Activity/></div><b>Chưa có dữ liệu</b><span>{text}</span></div>}
function DashboardPage({add}:{add:()=>void}){const [period,setPeriod]=useState('month');const [date,setDate]=useState(new Date().toISOString().slice(0,10));const d=useQuery({queryKey:['dashboard',period,date],queryFn:()=>api<Dashboard>(`/dashboard?period=${period}&date=${date}`),refetchInterval:15000});const tx=useData<Transaction[]>('transactions','/transactions?limit=8',15000);const cats=useData<Category[]>('categories','/categories');const accounts=useData<Account[]>('accounts','/accounts');const chart=useMemo(()=>{const rows=tx.data||[];const map=new Map<string,{day:string,income:number,expense:number}>();rows.forEach(t=>{const k=t.transaction_date.slice(0,10);const v=map.get(k)||{day:k.slice(8,10)+'/'+k.slice(5,7),income:0,expense:0};if(t.type==='income')v.income+=+t.amount;if(t.type==='expense'||t.type==='refund')v.expense+=+t.amount;map.set(k,v)});return [...map.values()].reverse()},[tx.data]);const total=accounts.data?.reduce((s,a)=>s+Number(a.balance),0)||Number(d.data?.total_balance||0);const hasSepay=accounts.data?.some(a=>a.connection_status==='connected'||a.sync_enabled);return <div className="stack-lg"><section className="welcome-row"><div><div className="eyebrow">TỔNG QUAN TÀI CHÍNH</div><h2>Dòng tiền của bạn, <em>trong tầm tay.</em></h2><p className="muted">Theo dõi và quản lý tài chính cá nhân mỗi ngày.</p></div><div className="period-control">{[['day','Ngày'],['week','Tuần'],['month','Tháng'],['year','Năm']].map(([v,l])=><button key={v} className={period===v?'selected':''} onClick={()=>setPeriod(v)}>{l}</button>)}</div></section>
 {d.isLoading?<Loading/>:d.isError?<ErrorState message={(d.error as Error).message} retry={()=>d.refetch()}/>:<><section className="balance-card"><div className="balance-top"><span><Wallet size={16}/> TỔNG SỐ DƯ</span><span className="balance-pill"><i/> Tài chính cá nhân</span></div><div className="balance-amount">{money(total)}</div><div className="balance-bottom"><span>Đang quản lý {accounts.data?.length||0} tài khoản</span><span>VND <ChevronDown size={14}/></span></div></section><section className="stats-grid"><Stat title="Tổng thu" value={money(d.data?.income)} icon={<ArrowDownLeft/>} tone="green"/><Stat title="Tổng chi" value={money(d.data?.expense)} icon={<ArrowUpRight/>} tone="red"/><Stat title="Còn lại" value={money(d.data?.remaining)} icon={<TrendingUp/>} tone="blue"/></section></>}
 <div className="two-col"><section className="panel"><div className="panel-head"><div><h3>Dòng tiền</h3><p>Thu nhập và chi tiêu gần đây</p></div><span className="tag">{period==='month'?'Tháng này':period==='week'?'Tuần này':period==='day'?'Hôm nay':'Năm nay'}</span></div>{tx.isLoading?<Loading/>:tx.isError?<ErrorState message={(tx.error as Error).message} retry={()=>tx.refetch()}/>:chart.length===0?<Empty text="Thêm giao dịch để xem biểu đồ dòng tiền."/>:<div className="chart"><ResponsiveContainer width="100%" height="100%"><AreaChart data={chart}><defs><linearGradient id="inc" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#10B981" stopOpacity={.22}/><stop offset="100%" stopColor="#10B981" stopOpacity={0}/></linearGradient></defs><CartesianGrid strokeDasharray="3 3" vertical={false} stroke="var(--line)"/><XAxis dataKey="day" tickLine={false} axisLine={false} tick={{fill:'var(--muted)',fontSize:11}}/><YAxis hide/><Tooltip formatter={(v:any)=>money(v)}/><Area type="monotone" dataKey="income" name="Thu" stroke="#10B981" fill="url(#inc)" strokeWidth={2}/><Area type="monotone" dataKey="expense" name="Chi" stroke="#EF6461" fill="none" strokeWidth={2}/></AreaChart></ResponsiveContainer></div>}<div className="legend"><span><i className="green-dot"/> Thu nhập</span><span><i className="red-dot"/> Chi tiêu</span></div></section>
 <section className="panel"><div className="panel-head"><div><h3>Tài khoản của tôi</h3><p>Số dư theo từng nguồn tiền</p></div><Landmark size={19} className="muted-icon"/></div>{accounts.isLoading?<Loading/>:accounts.isError?<ErrorState message={(accounts.error as Error).message} retry={()=>accounts.refetch()}/>:accounts.data?.length?<div className="account-list">{accounts.data.map(a=><div className="account-row" key={a.id}><div className="account-symbol"><Landmark size={18}/></div><div className="grow"><b>{a.name}</b><small>{a.bank_name||'Tài khoản cá nhân'}</small></div><strong>{money(a.balance)}</strong></div>)}</div>:<Empty text="Chưa có tài khoản."/>}</section></div>
 <section className="panel"><div className="panel-head"><div><h3>Giao dịch gần đây</h3><p>Các khoản thu chi mới nhất của bạn</p></div><a href="/transactions" className="text-link">Xem tất cả →</a></div>{tx.isLoading?<Loading/>:tx.isError?<ErrorState message={(tx.error as Error).message} retry={()=>tx.refetch()}/>:tx.data?.length?<TransactionTable rows={tx.data.slice(0,6)}/>:<Empty text="Chưa có giao dịch. Hãy thêm khoản thu hoặc chi đầu tiên."/>}</section>
 <div className="integration-note">
  <div className="integration-icon"><Cloud size={20}/></div>
  <div className="grow">
   <b>Kết nối MB Bank qua SePay</b>
   <p>{hasSepay ? 'Tài khoản MB Bank đã sẵn sàng nhận biến động số dư qua Webhook và SePay API.' : 'Gắn số tài khoản MB Bank và cấu hình SePay Token hoặc Webhook để tự động đọc biến động số dư.'}</p>
  </div>
  <NavLink to="/accounts" className={`status-chip ${hasSepay ? 'connected' : 'pending'}`} style={{textDecoration:'none'}}>{hasSepay ? 'Đã kết nối' : 'Cấu hình ngay'}</NavLink>
 </div></div>}
function Stat({title,value,icon,tone}:{title:string;value:string;icon:React.ReactNode;tone:string}){return <div className="stat-card"><div className={`stat-icon ${tone}`}>{icon}</div><span>{title}</span><b>{value}</b><small>Trong kỳ đã chọn</small></div>}
function TransactionTable({rows}:{rows:Transaction[]}){return <div className="table-wrap"><table><thead><tr><th>GIAO DỊCH</th><th>NGÀY</th><th>TÀI KHOẢN</th><th>PHÂN LOẠI</th><th className="right">SỐ TIỀN</th></tr></thead><tbody>{rows.map(t=><tr key={t.id}><td><div className="tx-name"><div className={`tx-symbol ${t.type==='income'?'positive':t.type==='expense'?'negative':''}`}>{t.type==='income'?<ArrowDownLeft size={16}/>:t.type==='expense'?<ArrowUpRight size={16}/>:<ArrowLeftRight size={16}/>}</div><div><b>{t.description||txLabels[t.type]}</b><small>{t.source==='sepay'?'MB Bank · tự động':t.source==='mock'?'Dữ liệu mô phỏng':'Thủ công'}</small></div></div></td><td>{dateText(t.transaction_date)}</td><td>{t.account_name}</td><td><span className="category-chip">{t.category_name||txLabels[t.type]}</span></td><td className={`right amount ${t.type==='income'?'positive-text':t.type==='expense'?'negative-text':''}`}>{t.type==='income'?'+':t.type==='expense'||t.type==='refund'?'-':''}{money(t.amount)}</td></tr>)}</tbody></table></div>}
function TransactionSheet({close,done}:{close:()=>void;done:()=>void}){const qc=useQueryClient();const acc=useData<Account[]>('accounts','/accounts');const cat=useData<Category[]>('categories','/categories');const [type,setType]=useState<TxType>('expense');const [account,setAccount]=useState('');const [target,setTarget]=useState('');const [category,setCategory]=useState('');const [amount,setAmount]=useState('');const [description,setDescription]=useState('');const [date,setDate]=useState(new Date().toISOString().slice(0,16));const [error,setError]=useState('');useEffect(()=>{if(acc.data?.length&&!account)setAccount(acc.data[0].id)},[acc.data]);const mutation=useMutation({mutationFn:()=>api('/transactions',{method:'POST',body:JSON.stringify({type,amount:Number(amount),bank_account_id:account,...(type==='transfer'?{transfer_account_id:target}:{}),...(category&&type!=='transfer'&&type!=='adjustment'?{category_id:category}:{}),description,transaction_date:new Date(date).toISOString(),source:'manual'})}),onSuccess:()=>{qc.invalidateQueries();done()},onError:(e:any)=>setError(e.message)});const schema=type==='adjustment'?Number(amount)!==0:Number(amount)>0;return <div className="sheet-backdrop" onMouseDown={e=>{if(e.target===e.currentTarget)close()}}><div className="sheet"><div className="sheet-handle"/><div className="sheet-head"><div><div className="eyebrow">QUẢN LÝ DÒNG TIỀN</div><h2>Thêm giao dịch</h2></div><button className="icon-btn" onClick={close}><X/></button></div><div className="type-tabs">{(['expense','income','transfer','refund','adjustment'] as TxType[]).map(t=><button key={t} className={type===t?'chosen':''} onClick={()=>setType(t)}>{txLabels[t]}</button>)}</div><label>Số tiền (VND)<input type="number" min="0" value={amount} onChange={e=>setAmount(e.target.value)} placeholder="0"/></label><label>Nội dung<input value={description} onChange={e=>setDescription(e.target.value)} placeholder="Ví dụ: Ăn trưa, lương tháng..."/></label><div className="form-row"><label>Tài khoản<select value={account} onChange={e=>setAccount(e.target.value)}>{acc.data?.map(a=><option key={a.id} value={a.id}>{a.name}</option>)}</select></label>{type==='transfer'&&<label>Tài khoản nhận<select value={target} onChange={e=>setTarget(e.target.value)}><option value="">Chọn tài khoản</option>{acc.data?.filter(a=>a.id!==account).map(a=><option key={a.id} value={a.id}>{a.name}</option>)}</select></label>}</div>{type!=='transfer'&&type!=='adjustment'&&<label>Danh mục<select value={category} onChange={e=>setCategory(e.target.value)}><option value="">Tự động phân loại</option>{cat.data?.filter(c=>c.kind===(type==='income'?'income':'expense')).map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label>}<label>Thời gian<input type="datetime-local" value={date} onChange={e=>setDate(e.target.value)}/></label>{error&&<div className="error-box">{error}</div>}<button className="primary-btn full" disabled={!schema||!account||(type==='transfer'&&!target)||mutation.isPending} onClick={()=>mutation.mutate()}>{mutation.isPending?'Đang lưu...':'Lưu giao dịch'}</button></div></div>}
function TransactionsPage({add}:{add:()=>void}){const [q,setQ]=useState('');const [type,setType]=useState('');const [start,setStart]=useState('');const [end,setEnd]=useState('');const query=useQuery({queryKey:['tx-list',q,type,start,end],queryFn:()=>api<Transaction[]>(`/transactions?limit=500${q?`&q=${encodeURIComponent(q)}`:''}${type?`&type=${type}`:''}${start?`&start=${start}`:''}${end?`&end=${end}`:''}`)});const groups=useMemo(()=>{const m=new Map<string,Transaction[]>();(query.data||[]).forEach(t=>{const k=t.transaction_date.slice(0,10);m.set(k,[...(m.get(k)||[]),t])});return [...m.entries()]},[query.data]);return <div className="stack-lg"><div className="page-actions"><div><h2>Lịch sử giao dịch</h2><p className="muted">Quản lý toàn bộ dòng tiền của bạn.</p></div><button className="primary-btn desktop-only" onClick={add}><Plus size={17}/> Thêm giao dịch</button></div><div className="filters"><div className="search-box"><Search size={17}/><input value={q} onChange={e=>setQ(e.target.value)} placeholder="Tìm theo nội dung giao dịch..."/></div><select value={type} onChange={e=>setType(e.target.value)}><option value="">Tất cả loại</option>{Object.entries(txLabels).map(([k,v])=><option value={k} key={k}>{v}</option>)}</select><input type="date" value={start} onChange={e=>setStart(e.target.value)}/><input type="date" value={end} onChange={e=>setEnd(e.target.value)}/></div>{query.isLoading?<Loading/>:query.isError?<ErrorState message={(query.error as Error).message} retry={()=>query.refetch()}/>:groups.length?groups.map(([day,rows])=>{const income=rows.filter(t=>t.type==='income').reduce((s,t)=>s+Number(t.amount),0);const expense=rows.filter(t=>t.type==='expense'||t.type==='refund').reduce((s,t)=>s+Number(t.amount),0);return <section className="panel" key={day}><div className="day-head"><b><CalendarDays size={17}/>{dateText(day)}</b><span className="day-totals"><i>Thu {money(income)}</i><i>Chi {money(expense)}</i></span></div><TransactionTable rows={rows}/></section>}):<Empty text="Không tìm thấy giao dịch phù hợp."/>}</div>}
function CategoriesPage({toast}:{toast:(s:string)=>void}){
 const qc=useQueryClient();
 const q=useData<Category[]>('categories','/categories');
 const rulesQ=useData<TransactionRule[]>('category-rules','/categories/rules');
 const [name,setName]=useState('');
 const [kind,setKind]=useState<'income'|'expense'>('expense');
 const [rulePattern,setRulePattern]=useState('');
 const [ruleKind,setRuleKind]=useState<'income'|'expense'>('expense');
 const [ruleCatId,setRuleCatId]=useState('');
 const [applyExisting,setApplyExisting]=useState(true);
 const ruleCats=useMemo(()=>(q.data||[]).filter(c=>c.kind===ruleKind),[q.data,ruleKind]);
 useEffect(()=>{if(ruleCats.length&&!ruleCats.some(c=>c.id===ruleCatId))setRuleCatId(ruleCats[0].id)},[ruleCats,ruleCatId]);
 const m=useMutation({mutationFn:()=>api('/categories',{method:'POST',body:JSON.stringify({name,kind})}),onSuccess:()=>{setName('');qc.invalidateQueries({queryKey:['categories']});toast('Đã tạo danh mục')},onError:(e:any)=>toast(e.message)});
 const addRule=useMutation({
  mutationFn:()=>api<TransactionRule>('/categories/rules',{method:'POST',body:JSON.stringify({pattern:rulePattern,kind:ruleKind,category_id:ruleCatId,apply_existing:applyExisting})}),
  onSuccess:(r)=>{setRulePattern('');qc.invalidateQueries();toast(r.updated_existing?`Đã lưu quy tắc và phân loại lại ${r.updated_existing} giao dịch cũ`:'Đã lưu quy tắc tự động phân loại')},
  onError:(e:any)=>toast(e.message),
 });
 const delRule=useMutation({
  mutationFn:(id:string)=>api(`/categories/rules/${id}`,{method:'DELETE'}),
  onSuccess:()=>{qc.invalidateQueries({queryKey:['category-rules']});toast('Đã xóa quy tắc')},
  onError:(e:any)=>toast(e.message),
 });
 return <div className="stack-lg">
  <div><h2>Danh mục thu chi</h2><p className="muted">Phân loại giao dịch để hiểu rõ dòng tiền.</p></div>
  <section className="panel"><h3>Tạo danh mục mới</h3><div className="inline-form"><input value={name} onChange={e=>setName(e.target.value)} placeholder="Tên danh mục mới"/><select value={kind} onChange={e=>setKind(e.target.value as any)}><option value="expense">Chi tiêu</option><option value="income">Thu nhập</option></select><button className="primary-btn" disabled={!name.trim()||m.isPending} onClick={()=>m.mutate()}><Plus size={16}/> Thêm</button></div></section>
  <section className="panel">
   <div className="panel-head"><div><h3>Quy tắc tự động phân loại (SePay)</h3><p className="muted">Khi SePay đồng bộ giao dịch mới (thu/chi), nội dung chứa từ khóa sẽ tự động xếp vào danh mục bạn chọn.</p></div><span className="tag">{rulesQ.data?.length||0}</span></div>
   <div className="inline-form">
    <input value={rulePattern} onChange={e=>setRulePattern(e.target.value)} placeholder="Từ khóa nội dung (vd: PHAM CONG MANH, AN SANG, GRAB)"/>
    <select value={ruleKind} onChange={e=>setRuleKind(e.target.value as 'income'|'expense')}><option value="expense">Chi tiêu (trừ tiền)</option><option value="income">Thu nhập (nhận tiền)</option></select>
    <select value={ruleCatId} onChange={e=>setRuleCatId(e.target.value)}>{ruleCats.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select>
    <button className="primary-btn" disabled={!rulePattern.trim()||!ruleCatId||addRule.isPending} onClick={()=>addRule.mutate()}><Plus size={16}/> Thêm quy tắc</button>
   </div>
   <label style={{display:'flex',alignItems:'center',gap:8,marginTop:10,fontSize:12,color:'var(--muted)',cursor:'pointer'}}>
    <input type="checkbox" checked={applyExisting} onChange={e=>setApplyExisting(e.target.checked)} style={{width:'auto'}}/>
    Áp dụng ngay cho các giao dịch cũ đang ở mục Khác / Thu nhập khác
   </label>
   {!!rulesQ.data?.length&&<div className="category-grid" style={{marginTop:14}}>{rulesQ.data.map(r=><div className="category-item" key={r.id}><span className="category-dot" style={{background:r.category_color}}/><div style={{flex:1,minWidth:0}}><b>{r.pattern}</b><small style={{display:'block'}}>{r.kind==='expense'?'Chi tiêu':'Thu nhập'} → {r.category_name}</small></div><button className="icon-btn" title="Xóa quy tắc" onClick={()=>delRule.mutate(r.id)}><Trash2 size={15}/></button></div>)}</div>}
  </section>
  {q.isLoading?<Loading/>:q.isError?<ErrorState message={(q.error as Error).message} retry={()=>q.refetch()}/>:<div className="two-col">{(['expense','income'] as const).map(k=><section className="panel" key={k}><div className="panel-head"><h3>{k==='expense'?'Danh mục chi tiêu':'Danh mục thu nhập'}</h3><span className="tag">{q.data?.filter(c=>c.kind===k).length||0}</span></div><div className="category-grid">{q.data?.filter(c=>c.kind===k).map(c=><div className="category-item" key={c.id}><span className="category-dot" style={{background:c.color}}/><b>{c.name}</b>{c.is_system&&<small>Mặc định</small>}</div>)}</div></section>)}</div>}
 </div>
}
function BudgetsPage({toast}:{toast:(s:string)=>void}){const now=new Date();const [month,setMonth]=useState(now.toISOString().slice(0,7));const [category,setCategory]=useState('');const [limit,setLimit]=useState('');const qc=useQueryClient();const q=useQuery({queryKey:['budgets',month],queryFn:()=>api<any[]>(`/budgets?month=${month}`)});const cats=useData<Category[]>('categories','/categories');const m=useMutation({mutationFn:()=>api('/budgets',{method:'POST',body:JSON.stringify({category_id:category||null,month:`${month}-01`,limit_amount:Number(limit)})}),onSuccess:()=>{qc.invalidateQueries({queryKey:['budgets']});setLimit('');toast('Đã lưu ngân sách')},onError:(e:any)=>toast(e.message)});return <div className="stack-lg"><div className="page-actions"><div><h2>Kế hoạch ngân sách</h2><p className="muted">Đặt giới hạn và theo dõi chi tiêu hàng tháng.</p></div><input type="month" value={month} onChange={e=>setMonth(e.target.value)}/></div><section className="panel"><h3>Thiết lập ngân sách</h3><div className="inline-form"><select value={category} onChange={e=>setCategory(e.target.value)}><option value="">Tổng ngân sách tháng</option>{cats.data?.filter(c=>c.kind==='expense').map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select><input type="number" value={limit} onChange={e=>setLimit(e.target.value)} placeholder="Hạn mức VND"/><button className="primary-btn" disabled={!Number(limit)||m.isPending} onClick={()=>m.mutate()}>Lưu ngân sách</button></div></section>{q.isLoading?<Loading/>:q.isError?<ErrorState message={(q.error as Error).message} retry={()=>q.refetch()}/>:q.data?.length?<div className="budget-grid">{q.data.map((b:any)=><div className="panel budget-card" key={b.id}><div className="panel-head"><h3>{b.category_name}</h3><span className={`status-chip ${b.level==='exceeded'?'danger':b.level==='critical'?'warning':'connected'}`}>{b.percent}%</span></div><b className="budget-spent">{money(b.spent)}</b><p className="muted">Hạn mức {money(b.limit_amount)}</p><div className="progress"><i style={{width:`${Math.min(100,b.percent)}%`}}/></div><small>Còn lại {money(b.remaining)}</small></div>)}</div>:<Empty text="Chưa có ngân sách trong tháng này."/>}</div>}
function ReportsPage(){const [period,setPeriod]=useState('month');const [date,setDate]=useState(new Date().toISOString().slice(0,10));const q=useQuery({queryKey:['report',period,date],queryFn:()=>api<any>(`/reports/summary?period=${period}&date=${date}`)});return <div className="stack-lg"><div className="page-actions"><div><h2>Báo cáo tài chính</h2><p className="muted">Phân tích thói quen thu chi của bạn.</p></div><div className="period-control">{[['day','Ngày'],['week','Tuần'],['month','Tháng'],['year','Năm']].map(([v,l])=><button key={v} className={period===v?'selected':''} onClick={()=>setPeriod(v)}>{l}</button>)}</div></div><label className="date-label">Ngày tham chiếu<input type="date" value={date} onChange={e=>setDate(e.target.value)}/></label>{q.isLoading?<Loading/>:q.isError?<ErrorState message={(q.error as Error).message} retry={()=>q.refetch()}/>:<><div className="stats-grid"><Stat title="Tổng thu" value={money(q.data.income)} icon={<ArrowDownLeft/>} tone="green"/><Stat title="Tổng chi" value={money(q.data.expense)} icon={<ArrowUpRight/>} tone="red"/><Stat title="Chênh lệch" value={money(Number(q.data.income)-Number(q.data.expense))} icon={<TrendingUp/>} tone="blue"/></div><section className="panel"><h3>Chi tiết dữ liệu kỳ báo cáo</h3><pre className="json-preview">{JSON.stringify(q.data,null,2)}</pre></section></>}</div>}
function AccountsPage({toast}:{toast:(s:string)=>void}){
 const q=useData<Account[]>('accounts','/accounts');
 const cfg=useData<SepayConfig>('sepay-config','/sepay/config');
 const logs=useData<SyncLog[]>('sepay-logs','/sepay/logs');
 const qc=useQueryClient();
 const [name,setName]=useState('');
 const [bank,setBank]=useState('MBBank');
 const [accNum,setAccNum]=useState('');
 const [apiToken,setApiToken]=useState('');
 const [webhookKey,setWebhookKey]=useState('');
 const [testAccId,setTestAccId]=useState('');
 const [testType,setTestType]=useState<'in'|'out'>('in');
 const [testAmt,setTestAmt]=useState('50000');
 const [testDesc,setTestDesc]=useState('MBBANK CHUYEN KHOAN TEST SEPAY');
 const [editId,setEditId]=useState('');
 const [editNum,setEditNum]=useState('');

 useEffect(()=>{if(q.data?.length&&!testAccId){const mb=q.data.find(a=>a.type==='bank')||q.data[0];setTestAccId(mb.id)}},[q.data,testAccId]);

 const m=useMutation({
  mutationFn:()=>api('/accounts',{method:'POST',body:JSON.stringify({name,bank_name:bank,account_number:accNum,type:'bank',opening_balance:0,sync_enabled:Boolean(accNum.trim())})}),
  onSuccess:()=>{qc.invalidateQueries({queryKey:['accounts']});setName('');setAccNum('');toast('Đã thêm tài khoản')},
  onError:(e:any)=>toast(e.message)
 });
 const updateAcc=useMutation({
  mutationFn:({id,account_number}:{id:string;account_number:string})=>api(`/accounts/${id}`,{method:'PATCH',body:JSON.stringify({account_number,sync_enabled:Boolean(account_number.trim())})}),
  onSuccess:()=>{qc.invalidateQueries({queryKey:['accounts']});setEditId('');toast('Đã cập nhật số tài khoản')},
  onError:(e:any)=>toast(e.message)
 });
 const saveCfg=useMutation({
  mutationFn:()=>api<SepayConfig>('/sepay/config',{method:'PUT',body:JSON.stringify({...(apiToken?{api_token:apiToken}:{}),...(webhookKey?{webhook_api_key:webhookKey}:{})})}),
  onSuccess:()=>{qc.invalidateQueries({queryKey:['sepay-config']});setApiToken('');setWebhookKey('');toast('Đã lưu cấu hình SePay')},
  onError:(e:any)=>toast(e.message)
 });
 const syncNow=useMutation({
  mutationFn:()=>api<SepaySyncResult>('/sepay/sync',{method:'POST',body:JSON.stringify({})}),
  onSuccess:(r)=>{qc.invalidateQueries();toast(r.message)},
  onError:(e:any)=>toast(e.message)
 });
 const testWebhook=useMutation({
  mutationFn:()=>api<SepaySyncResult>('/sepay/test-webhook',{method:'POST',body:JSON.stringify({account_id:testAccId,transfer_type:testType,amount:Number(testAmt),content:testDesc})}),
  onSuccess:(r)=>{qc.invalidateQueries();toast(r.message)},
  onError:(e:any)=>toast(e.message)
 });

 return <div className="stack-lg">
  <div><h2>Tài khoản & ngân hàng</h2><p className="muted">Quản lý nguồn tiền và kết nối trực tiếp SePay đọc biến động số dư MBBank.</p></div>
  <section className="panel">
   <h3>Thêm tài khoản ngân hàng</h3>
   <div className="inline-form">
    <input value={name} onChange={e=>setName(e.target.value)} placeholder="Tên tài khoản (VD: MB Bank chính)"/>
    <input value={bank} onChange={e=>setBank(e.target.value)} placeholder="Ngân hàng (VD: MBBank)"/>
    <input value={accNum} onChange={e=>setAccNum(e.target.value)} placeholder="Số tài khoản MBBank (để nhận SePay)"/>
    <button className="primary-btn" disabled={!name.trim()||m.isPending} onClick={()=>m.mutate()}><Plus size={16}/> Thêm</button>
   </div>
  </section>
  {q.isLoading?<Loading/>:q.isError?<ErrorState message={(q.error as Error).message} retry={()=>q.refetch()}/>:q.data?.map(a=><section className="panel account-detail" key={a.id}>
   <div className="account-symbol"><Landmark/></div>
   <div className="grow">
    <b>{a.name}</b>
    <p className="muted">{a.bank_name||'Tiền mặt'} · {a.type==='cash'?'Tiền mặt':'Ngân hàng'}{a.account_number?` · STK: ${a.account_number}`:''}</p>
    {editId===a.id?<div className="inline-form" style={{marginTop:8}}>
     <input value={editNum} onChange={e=>setEditNum(e.target.value)} placeholder="Nhập số tài khoản MBBank"/>
     <button className="primary-btn" disabled={updateAcc.isPending} onClick={()=>updateAcc.mutate({id:a.id,account_number:editNum})}>Lưu</button>
     <button className="secondary-btn" onClick={()=>setEditId('')}>Hủy</button>
    </div>:<div style={{display:'flex',gap:8,alignItems:'center',marginTop:6,flexWrap:'wrap'}}>
     <span className={`status-chip ${a.connection_status==='connected'?'connected':'pending'}`}>{a.connection_status==='connected'?'Đang kết nối SePay':a.sync_enabled?'Chờ biến động':'Chưa kết nối'}</span>
     {a.type==='bank'&&<button className="secondary-btn" style={{padding:'5px 10px',fontSize:11}} onClick={()=>{setEditId(a.id);setEditNum(a.account_number||'')}}>{a.account_number?'Sửa STK':'Gắn STK MBBank'}</button>}
    </div>}
   </div>
   <div className="right"><b>{money(a.balance)}</b><small className="muted">{a.last_synced_at?`Đồng bộ ${dateTime(a.last_synced_at)}`:'Chưa có dữ liệu đồng bộ'}</small></div>
  </section>)}

  <section className="panel settings-section">
   <div className="panel-head">
    <div><h3>Kết nối SePay (MBBank)</h3><p className="muted">Nhận biến động số dư tự động qua Webhook hoặc kéo giao dịch trực tiếp từ SePay API.</p></div>
    <button className="primary-btn" disabled={syncNow.isPending} onClick={()=>syncNow.mutate()}><RefreshCw size={15}/> {syncNow.isPending?'Đang đồng bộ...':'Đồng bộ từ SePay'}</button>
   </div>
   <label>Webhook URL (dán vào cấu hình Webhook trên SePay)
    <div className="inline-form">
     <input readOnly value={cfg.data?.webhook_url||`${API_BASE}/api/v1/sepay/webhook`}/>
     <button className="secondary-btn" onClick={()=>{navigator.clipboard?.writeText(cfg.data?.webhook_url||`${API_BASE}/api/v1/sepay/webhook`);toast('Đã sao chép Webhook URL')}}>Sao chép</button>
    </div>
   </label>
   <div className="form-row">
    <label>SePay API Token {cfg.data?.has_api_token&&<small className="muted">(Đã lưu: {cfg.data.api_token_masked})</small>}
     <input type="password" value={apiToken} onChange={e=>setApiToken(e.target.value)} placeholder="Dán API Token từ my.sepay.vn"/>
    </label>
    <label>Webhook API Key {cfg.data?.has_webhook_key&&<small className="muted">(Đã lưu: {cfg.data.webhook_key_masked})</small>}
     <input type="password" value={webhookKey} onChange={e=>setWebhookKey(e.target.value)} placeholder="Khóa Authorization Apikey (tùy chọn)"/>
    </label>
   </div>
   <div><button className="primary-btn" disabled={(!apiToken&&!webhookKey)||saveCfg.isPending} onClick={()=>saveCfg.mutate()}>{saveCfg.isPending?'Đang lưu...':'Lưu cấu hình SePay'}</button></div>
  </section>

  <section className="panel settings-section">
   <div><h3>Test biến động số dư MBBank</h3><p className="muted">Mô phỏng 1 thông báo SePay để kiểm tra cộng/trừ số dư và tự động phân loại ngay trên máy.</p></div>
   <div className="inline-form">
    <select value={testAccId} onChange={e=>setTestAccId(e.target.value)}>{q.data?.map(a=><option key={a.id} value={a.id}>{a.name}{a.account_number?` (${a.account_number})`:''}</option>)}</select>
    <select value={testType} onChange={e=>setTestType(e.target.value as 'in'|'out')}><option value="in">Tiền vào (+)</option><option value="out">Tiền ra (-)</option></select>
    <input type="number" min="1" value={testAmt} onChange={e=>setTestAmt(e.target.value)} placeholder="Số tiền"/>
    <input value={testDesc} onChange={e=>setTestDesc(e.target.value)} placeholder="Nội dung chuyển khoản"/>
    <button className="secondary-btn" disabled={!testAccId||!Number(testAmt)||testWebhook.isPending} onClick={()=>testWebhook.mutate()}>Gửi test</button>
   </div>
  </section>

  {!!logs.data?.length&&<section className="panel">
   <div className="panel-head"><div><h3>Lịch sử đồng bộ SePay</h3><p className="muted">20 lần nhận webhook / đồng bộ gần nhất</p></div></div>
   <div className="table-wrap"><table><thead><tr><th>THỜI GIAN</th><th>TÀI KHOẢN</th><th>TRẠNG THÁI</th><th className="right">GIAO DỊCH MỚI</th></tr></thead><tbody>
    {logs.data.map(l=><tr key={l.id}><td>{dateTime(l.started_at)}</td><td>{l.account_name}</td><td><span className={`status-chip ${l.status==='ok'?'connected':'danger'}`}>{l.status==='ok'?'Thành công':'Lỗi'}</span>{l.error_message&&<small className="muted" style={{display:'block'}}>{l.error_message}</small>}</td><td className="right">{l.imported}</td></tr>)}
   </tbody></table></div>
  </section>}
 </div>}
function SettingsPage({toast,logout}:{toast:(s:string)=>void;logout:()=>void}){const [profile,setProfile]=useState<any>(null);const [name,setName]=useState('');const [err,setErr]=useState('');const q=useQuery({queryKey:['profile'],queryFn:()=>api<any>('/me')});useEffect(()=>{if(q.data){setProfile(q.data);setName(q.data.display_name||'')}},[q.data]);const save=async()=>{try{await api('/me',{method:'PATCH',body:JSON.stringify({display_name:name})});toast('Đã cập nhật hồ sơ')}catch(e:any){setErr(e.message)}};const exportCsv=async()=>{try{const token=localStorage.getItem('mf_token');const r=await fetch(`${API_BASE}/api/v1/export/transactions.csv`,{headers:{Authorization:`Bearer ${token}`}});if(!r.ok)throw new Error('Không thể xuất CSV');const blob=await r.blob();const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download='moneyflow.csv';a.click();URL.revokeObjectURL(url)}catch(e:any){setErr(e.message)}};return <div className="stack-lg"><div><h2>Cài đặt</h2><p className="muted">Quản lý hồ sơ và tùy chỉnh ứng dụng.</p></div><section className="panel settings-section"><h3>Hồ sơ cá nhân</h3>{q.isLoading?<Loading/>:q.isError?<ErrorState message={(q.error as Error).message} retry={()=>q.refetch()}/>:<><label>Tên hiển thị<input value={name} onChange={e=>setName(e.target.value)}/></label><label>Email<input value={profile?.email||''} disabled/></label><button className="primary-btn" onClick={save}>Lưu thay đổi</button></>}</section><section className="panel settings-section"><h3>Dữ liệu & quyền riêng tư</h3><p className="muted">Xuất lịch sử giao dịch để lưu trữ cá nhân.</p><button className="secondary-btn" onClick={exportCsv}><FileDown size={17}/> Xuất giao dịch CSV</button>{err&&<div className="error-box">{err}</div>}</section><section className="panel settings-section"><h3>Giao diện</h3><p className="muted">Sử dụng nút mặt trăng / mặt trời trên thanh tiêu đề để đổi sáng tối.</p><div className="status-chip connected">Đã hỗ trợ Light / Dark mode</div></section><button className="danger-btn" onClick={logout}><LogOut size={17}/> Đăng xuất tài khoản</button></div>}
export default App;
