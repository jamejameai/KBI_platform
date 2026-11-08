import { useState, useEffect } from 'react';
import { 
  Store, 
  ShoppingBag, 
  Clock, 
  Volume2, 
  VolumeX, 
  ChefHat, 
  Plus
} from 'lucide-react';

interface OrderItem {
  id: string;
  nameKm: string;
  nameEn: string;
  quantity: number;
  priceKhr: number;
  priceUsd: number;
  instructions?: string;
}

interface Order {
  id: string;
  orderNumber: string;
  status: 'pending' | 'preparing' | 'ready' | 'picked_up' | 'delivered' | 'rejected';
  createdAt: string;
  customerName: string;
  customerPhone: string;
  items: OrderItem[];
  subtotalKhr: number;
  subtotalUsd: number;
  deliveryFeeKhr: number;
  deliveryFeeUsd: number;
  notes?: string;
  assignedDriver?: {
    name: string;
    phone: string;
    plateNumber: string;
  };
}

const INITIAL_ORDERS: Order[] = [
  {
    id: 'ord-101',
    orderNumber: 'ORD-20261108-9914',
    status: 'pending',
    createdAt: '1 min ago',
    customerName: 'សុខ ជា (Sok Chea)',
    customerPhone: '+855 12 345 678',
    subtotalKhr: 20000,
    subtotalUsd: 5.00,
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    notes: 'Please add extra soup and chili',
    items: [
      { id: 'item-1', nameKm: 'គុយទាវសាច់គោពិសេស', nameEn: 'Special Beef Noodle', quantity: 1, priceKhr: 14000, priceUsd: 3.50 },
      { id: 'item-2', nameKm: 'កាហ្វេទឹកដោះគោក្តៅ', nameEn: 'Hot Milk Coffee', quantity: 1, priceKhr: 6000, priceUsd: 1.50 }
    ]
  },
  {
    id: 'ord-102',
    orderNumber: 'ORD-20261108-9910',
    status: 'preparing',
    createdAt: '8 min ago',
    customerName: 'លីណា វ៉ាន់ (Lina Van)',
    customerPhone: '+855 70 889 900',
    subtotalKhr: 16000,
    subtotalUsd: 4.00,
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    assignedDriver: {
      name: 'Vanna (#DRV-88)',
      phone: '+855 98 112 233',
      plateNumber: '1KC-8921'
    },
    items: [
      { id: 'item-3', nameKm: 'បាយសាច់ជ្រូកពងទាចៀន', nameEn: 'Pork Rice with Fried Egg', quantity: 2, priceKhr: 16000, priceUsd: 4.00 }
    ]
  }
];

export default function App() {
  const [orders, setOrders] = useState<Order[]>(INITIAL_ORDERS);
  const [activeTab, setActiveTab] = useState<'orders' | 'menu' | 'hours' | 'profile'>('orders');
  const [isOpen, setIsOpen] = useState(true);
  const [soundEnabled, setSoundEnabled] = useState(true);
  const [lang, setLang] = useState<'km' | 'en'>('km');

  // Web Audio API Synthesizer for kitchen incoming order chime
  const playChime = () => {
    try {
      const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      const ctx = new AudioCtx();
      const now = ctx.currentTime;
      
      const osc1 = ctx.createOscillator();
      const osc2 = ctx.createOscillator();
      const gain = ctx.createGain();

      osc1.type = 'sine';
      osc1.frequency.setValueAtTime(587.33, now); // D5
      osc1.frequency.exponentialRampToValueAtTime(880, now + 0.25); // A5

      osc2.type = 'triangle';
      osc2.frequency.setValueAtTime(880, now); // A5
      osc2.frequency.exponentialRampToValueAtTime(1174.66, now + 0.25); // D6

      gain.gain.setValueAtTime(0.2, now);
      gain.gain.exponentialRampToValueAtTime(0.001, now + 0.7);

      osc1.connect(gain);
      osc2.connect(gain);
      gain.connect(ctx.destination);

      osc1.start(now);
      osc2.start(now);
      osc1.stop(now + 0.7);
      osc2.stop(now + 0.7);
    } catch (e) {
      console.log('Audio chime ready', e);
    }
  };

  useEffect(() => {
    const hasPending = orders.some(o => o.status === 'pending');
    if (hasPending && soundEnabled) {
      playChime();
    }
  }, [orders, soundEnabled]);

  const handleAcceptOrder = (orderId: string) => {
    setOrders(prev => prev.map(o => o.id === orderId ? { ...o, status: 'preparing' } : o));
  };

  const handleRejectOrder = (orderId: string) => {
    const reason = prompt(lang === 'km' ? 'សូមបញ្ជាក់មូលហេតុនៃការបដិសេធ:' : 'Reason for rejection:');
    if (reason !== null) {
      setOrders(prev => prev.map(o => o.id === orderId ? { ...o, status: 'rejected' } : o));
    }
  };

  const handleMarkReady = (orderId: string) => {
    setOrders(prev => prev.map(o => o.id === orderId ? { ...o, status: 'ready' } : o));
  };

  const pendingCount = orders.filter(o => o.status === 'pending').length;

  return (
    <div className="min-h-screen bg-white flex flex-col text-angkor-dark font-sans">
      {/* Top Header */}
      <header className="bg-white border-b border-angkor-border sticky top-0 z-30">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <img 
              src="/angkor_logo.jpg" 
              alt="ANGKOR" 
              className="w-8 h-8 rounded-lg object-cover border border-angkor-border"
            />
            <div>
              <div className="flex items-center gap-2">
                <span className="font-semibold text-sm tracking-tight text-angkor-dark">
                  ANGKOR
                </span>
                <span className="text-angkor-gray text-xs">•</span>
                <h1 className="font-medium text-sm text-angkor-dark">
                  {lang === 'km' ? 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង' : 'Original Phnom Penh Noodle (BKK1)'}
                </h1>
                <span className="inline-flex items-center px-2 py-0.5 rounded text-[11px] font-medium bg-angkor-pale-green text-angkor-dark">
                  {isOpen ? (lang === 'km' ? 'បើកដំណើរការ' : 'Open') : (lang === 'km' ? 'បិទ' : 'Closed')}
                </span>
              </div>
              <p className="text-[11px] text-angkor-gray">
                {lang === 'km' ? 'ផ្ទាំងគ្រប់គ្រងអាជីវករ • ០% កម្រៃជើងសារ' : 'Merchant Operations • 0% Commission'}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2">
            {/* Store Open/Close Toggle */}
            <button 
              onClick={() => setIsOpen(!isOpen)}
              className={`px-3 py-1.5 rounded-lg text-xs font-medium transition flex items-center gap-1.5 ${
                isOpen 
                  ? 'bg-angkor-light-gray text-angkor-dark hover:bg-gray-200' 
                  : 'bg-red-50 text-red-800'
              }`}
            >
              <Clock className="w-3.5 h-3.5 text-angkor-gray" />
              <span>{isOpen ? (lang === 'km' ? 'បើកលក់' : 'Open') : (lang === 'km' ? 'ផ្អាកសិន' : 'Paused')}</span>
            </button>

            {/* Sound Alert Toggle */}
            <button 
              onClick={() => {
                setSoundEnabled(!soundEnabled);
                if (!soundEnabled) playChime();
              }}
              title="Toggle audio alerts"
              className="p-2 rounded-lg text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray transition"
            >
              {soundEnabled ? <Volume2 className="w-4 h-4 text-angkor-dark" /> : <VolumeX className="w-4 h-4" />}
            </button>

            {/* Language Switch */}
            <div className="flex bg-angkor-light-gray p-0.5 rounded-lg text-xs font-medium">
              <button 
                onClick={() => setLang('km')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'km' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'}`}
              >
                ខ្មែរ
              </button>
              <button 
                onClick={() => setLang('en')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'en' ? 'bg-white text-angkor-dark shadow-sm' : 'text-angkor-gray'}`}
              >
                EN
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* Main Workspace */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6 w-full flex-1 flex flex-col md:flex-row gap-8">
        {/* Sidebar Nav */}
        <nav className="w-full md:w-56 shrink-0 space-y-1">
          <button 
            onClick={() => setActiveTab('orders')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'orders' 
                ? 'bg-angkor-pale-green text-angkor-dark' 
                : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <ShoppingBag className="w-4 h-4" />
              <span>{lang === 'km' ? 'ការកុម្ម៉ង់' : 'Live Orders'}</span>
            </div>
            {pendingCount > 0 && (
              <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-angkor-dark text-white">
                {pendingCount}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('menu')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'menu' 
                ? 'bg-angkor-pale-green text-angkor-dark' 
                : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <ChefHat className="w-4 h-4" />
            <span>{lang === 'km' ? 'បញ្ជីម្ហូប & តម្លៃ' : 'Menu & Pricing'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('hours')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'hours' 
                ? 'bg-angkor-pale-green text-angkor-dark' 
                : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <Clock className="w-4 h-4" />
            <span>{lang === 'km' ? 'ម៉ោងបើកលក់' : 'Operating Hours'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('profile')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-medium transition ${
              activeTab === 'profile' 
                ? 'bg-angkor-pale-green text-angkor-dark' 
                : 'text-angkor-gray hover:text-angkor-dark hover:bg-angkor-light-gray'
            }`}
          >
            <Store className="w-4 h-4" />
            <span>{lang === 'km' ? 'ព័ត៌មានហាង' : 'Shop Profile'}</span>
          </button>

          <div className="pt-8 text-xs text-angkor-gray space-y-1">
            <p className="font-medium text-angkor-dark">0% Commission</p>
            <p className="leading-relaxed">
              {lang === 'km' 
                ? 'ប្រាក់ចំណូល ១០០% ជារបស់អាជីវករ' 
                : '100% of product revenue belongs to you.'}
            </p>
          </div>
        </nav>

        {/* Main Content Area */}
        <main className="flex-1 space-y-6">
          {activeTab === 'orders' && (
            <div className="space-y-4">
              {/* Summary Metrics */}
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                <div className="p-4 rounded-xl border border-angkor-border bg-white">
                  <span className="text-xs text-angkor-gray font-medium">
                    {lang === 'km' ? 'រង់ចាំការយល់ព្រម' : 'Awaiting Confirmation'}
                  </span>
                  <p className="text-2xl font-semibold text-angkor-dark mt-1">{pendingCount}</p>
                </div>

                <div className="p-4 rounded-xl border border-angkor-border bg-white">
                  <span className="text-xs text-angkor-gray font-medium">
                    {lang === 'km' ? 'កំពុងចម្អិន' : 'In Preparation'}
                  </span>
                  <p className="text-2xl font-semibold text-angkor-dark mt-1">
                    {orders.filter(o => o.status === 'preparing').length}
                  </p>
                </div>

                <div className="p-4 rounded-xl border border-angkor-border bg-white">
                  <span className="text-xs text-angkor-gray font-medium">
                    {lang === 'km' ? 'ចំណូលលក់ថ្ងៃនេះ' : "Today's Gross Sales"}
                  </span>
                  <p className="text-2xl font-semibold text-angkor-dark mt-1">36,000 ៛ ($9.00)</p>
                </div>
              </div>

              {/* Orders List */}
              <div className="space-y-3">
                {orders.map(order => (
                  <div 
                    key={order.id} 
                    className={`rounded-xl border transition ${
                      order.status === 'pending' 
                        ? 'border-angkor-dark bg-white' 
                        : 'border-angkor-border bg-white'
                    }`}
                  >
                    <div className="px-5 py-3.5 border-b border-angkor-border flex items-center justify-between">
                      <div className="flex items-center gap-3">
                        <span className="font-mono font-medium text-xs text-angkor-dark">{order.orderNumber}</span>
                        <span className="text-xs text-angkor-gray">{order.createdAt}</span>
                        {order.status === 'pending' && (
                          <span className="px-2 py-0.5 rounded text-[11px] font-medium bg-angkor-pale-green text-angkor-dark">
                            {lang === 'km' ? 'ថ្មី' : 'New'}
                          </span>
                        )}
                        {order.status === 'preparing' && (
                          <span className="px-2 py-0.5 rounded text-[11px] font-medium bg-angkor-light-gray text-angkor-dark">
                            {lang === 'km' ? 'កំពុងចម្អិន' : 'Cooking'}
                          </span>
                        )}
                      </div>

                      <div className="text-right">
                        <span className="text-xs font-semibold text-angkor-dark">
                          {order.subtotalKhr.toLocaleString()} ៛ (${order.subtotalUsd.toFixed(2)})
                        </span>
                      </div>
                    </div>

                    <div className="p-5 space-y-3">
                      <div className="flex justify-between items-center text-xs text-angkor-gray">
                        <span>{order.customerName} • {order.customerPhone}</span>
                        {order.assignedDriver && (
                          <span className="text-angkor-dark font-medium">
                            Driver: {order.assignedDriver.name}
                          </span>
                        )}
                      </div>

                      <div className="space-y-1 py-1">
                        {order.items.map(item => (
                          <div key={item.id} className="flex justify-between items-center text-sm">
                            <span className="text-angkor-dark font-normal">
                              {item.quantity}x {lang === 'km' ? item.nameKm : item.nameEn}
                            </span>
                            <span className="text-angkor-gray text-xs">
                              {item.priceKhr.toLocaleString()} ៛
                            </span>
                          </div>
                        ))}
                      </div>

                      {order.notes && (
                        <p className="text-xs text-angkor-gray bg-angkor-light-gray p-2.5 rounded-lg">
                          <strong className="text-angkor-dark">Note:</strong> {order.notes}
                        </p>
                      )}

                      <div className="pt-2 flex justify-end gap-2">
                        {order.status === 'pending' && (
                          <>
                            <button 
                              onClick={() => handleRejectOrder(order.id)}
                              className="px-4 py-2 bg-angkor-light-gray hover:bg-gray-200 text-angkor-dark rounded-lg text-xs font-medium transition"
                            >
                              {lang === 'km' ? 'បដិសេធ' : 'Decline'}
                            </button>
                            <button 
                              onClick={() => handleAcceptOrder(order.id)}
                              className="px-5 py-2 bg-angkor-dark hover:bg-black text-white rounded-lg text-xs font-medium transition"
                            >
                              {lang === 'km' ? 'យល់ព្រម & ចម្អិន' : 'Accept & Cook'}
                            </button>
                          </>
                        )}

                        {order.status === 'preparing' && (
                          <button 
                            onClick={() => handleMarkReady(order.id)}
                            className="px-5 py-2 bg-angkor-dark hover:bg-black text-white rounded-lg text-xs font-medium transition"
                          >
                            {lang === 'km' ? 'រួចរាល់សម្រាប់អ្នកដឹក' : 'Mark Ready for Pickup'}
                          </button>
                        )}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}

          {activeTab === 'menu' && (
            <div className="space-y-4">
              <div className="flex justify-between items-center">
                <h2 className="font-semibold text-lg text-angkor-dark">
                  {lang === 'km' ? 'បញ្ជីមុខទំនិញ និងតម្លៃ' : 'Products & Pricing'}
                </h2>
                <button className="px-3.5 py-2 bg-angkor-dark hover:bg-black text-white rounded-lg text-xs font-medium transition flex items-center gap-1.5">
                  <Plus className="w-3.5 h-3.5" />
                  <span>{lang === 'km' ? 'បន្ថែមមុខទំនិញ' : 'Add Item'}</span>
                </button>
              </div>

              <div className="border border-angkor-border rounded-xl overflow-hidden">
                <table className="min-w-full divide-y divide-angkor-border text-xs">
                  <thead className="bg-angkor-light-gray font-medium text-angkor-gray">
                    <tr>
                      <th className="px-4 py-3 text-left">Product</th>
                      <th className="px-4 py-3 text-left">KHR Price</th>
                      <th className="px-4 py-3 text-left">USD Price</th>
                      <th className="px-4 py-3 text-center">Status</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-angkor-border font-normal text-angkor-dark">
                    <tr>
                      <td className="px-4 py-3 font-medium">គុយទាវសាច់គោពិសេស (Special Beef Noodle)</td>
                      <td className="px-4 py-3">14,000 ៛</td>
                      <td className="px-4 py-3 text-angkor-gray">$3.50</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded bg-angkor-pale-green text-angkor-dark text-[11px] font-medium">In Stock</span>
                      </td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-medium">កាហ្វេទឹកដោះគោក្តៅ (Hot Milk Coffee)</td>
                      <td className="px-4 py-3">6,000 ៛</td>
                      <td className="px-4 py-3 text-angkor-gray">$1.50</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded bg-angkor-pale-green text-angkor-dark text-[11px] font-medium">In Stock</span>
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {activeTab === 'hours' && (
            <div className="space-y-4">
              <h2 className="font-semibold text-lg text-angkor-dark">
                {lang === 'km' ? 'ម៉ោងប្រតិបត្តិការ' : 'Operating Schedule'}
              </h2>
              <div className="p-4 rounded-xl border border-angkor-border flex justify-between text-xs">
                <span className="text-angkor-gray font-medium">Monday – Sunday:</span>
                <span className="text-angkor-dark font-medium">06:30 AM – 08:30 PM</span>
              </div>
            </div>
          )}

          {activeTab === 'profile' && (
            <div className="space-y-4">
              <h2 className="font-semibold text-lg text-angkor-dark">
                {lang === 'km' ? 'ព័ត៌មានអាជីវកម្ម' : 'Merchant Profile'}
              </h2>
              <div className="p-4 rounded-xl border border-angkor-border space-y-3 text-xs">
                <div>
                  <span className="text-angkor-gray block">Store Name:</span>
                  <span className="text-angkor-dark font-medium">គុយទាវភ្នំពេញ សាខាបឹងកេងកង (BKK1)</span>
                </div>
                <div>
                  <span className="text-angkor-gray block">Phone:</span>
                  <span className="text-angkor-dark font-medium">+855 12 889 911</span>
                </div>
                <div>
                  <span className="text-angkor-gray block">Address:</span>
                  <span className="text-angkor-dark font-medium">Street 310, Boeung Keng Kang 1, Phnom Penh</span>
                </div>
              </div>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}
