import { useState, useEffect } from 'react';
import { 
  Store, 
  ShoppingBag, 
  Clock, 
  Bell, 
  CheckCircle2, 
  XCircle, 
  AlertCircle, 
  Volume2, 
  VolumeX, 
  ChefHat, 
  PackageCheck,
  TrendingUp,
  PhoneCall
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
    createdAt: '1 នាទីមុន (1m ago)',
    customerName: 'សុខ ជា (Sok Chea)',
    customerPhone: '+855 12 345 678',
    subtotalKhr: 20000,
    subtotalUsd: 5.00,
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    notes: 'សូមដាក់ម្ទេសច្រើនបន្តិច (Please add extra chili)',
    items: [
      { id: 'item-1', nameKm: 'គុយទាវសាច់គោពិសេស', nameEn: 'Special Beef Noodle', quantity: 1, priceKhr: 14000, priceUsd: 3.50 },
      { id: 'item-2', nameKm: 'កាហ្វេទឹកដោះគោក្តៅ', nameEn: 'Hot Milk Coffee', quantity: 1, priceKhr: 6000, priceUsd: 1.50 }
    ]
  },
  {
    id: 'ord-102',
    orderNumber: 'ORD-20261108-9910',
    status: 'preparing',
    createdAt: '8 នាទីមុន (8m ago)',
    customerName: 'លីណា វ៉ាន់ (Lina Van)',
    customerPhone: '+855 70 889 900',
    subtotalKhr: 16000,
    subtotalUsd: 4.00,
    deliveryFeeKhr: 3000,
    deliveryFeeUsd: 0.75,
    assignedDriver: {
      name: 'បង វណ្ណា (#DRV-88)',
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

  // Play audio alert for pending orders
  useEffect(() => {
    const hasPending = orders.some(o => o.status === 'pending');
    if (hasPending && soundEnabled) {
      // In production, instantiate Web Audio API synthesizer ping
      console.log('Incoming Order Audible Alert');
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
    <div className="min-h-screen bg-gray-50 flex flex-col text-gray-900 font-sans">
      {/* Top Bar */}
      <header className="bg-white border-b border-gray-200 sticky top-0 z-30 shadow-sm">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-brand-700 flex items-center justify-center text-white font-bold text-lg shadow-sm">
              🍜
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h1 className="font-heading font-bold text-lg text-gray-900 leading-tight">
                  {lang === 'km' ? 'គុយទាវភ្នំពេញ សាខាបឹងកេងកង' : 'Original Phnom Penh Noodle (BKK1)'}
                </h1>
                <span className="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold bg-emerald-100 text-emerald-800 border border-emerald-200">
                  {isOpen ? (lang === 'km' ? '● បើកដំណើរការ' : '● Open') : (lang === 'km' ? '○ បិទទ្វារ' : '○ Closed')}
                </span>
              </div>
              <p className="text-xs text-gray-500">
                {lang === 'km' ? 'ផ្ទាំងគ្រប់គ្រងអាជីវករ • ០% កម្រៃជើងសារ' : 'Merchant Portal • 0% Platform Commission'}
              </p>
            </div>
          </div>

          <div className="flex items-center gap-3">
            {/* Store Open/Close Toggle */}
            <button 
              onClick={() => setIsOpen(!isOpen)}
              className={`px-3 py-1.5 rounded-lg text-xs font-bold transition flex items-center gap-1.5 ${
                isOpen 
                  ? 'bg-emerald-50 text-emerald-800 border border-emerald-300 hover:bg-emerald-100' 
                  : 'bg-red-50 text-red-800 border border-red-300 hover:bg-red-100'
              }`}
            >
              <Clock className="w-3.5 h-3.5" />
              <span>{isOpen ? (lang === 'km' ? 'បើកលក់' : 'Open for Orders') : (lang === 'km' ? 'ផ្អាកសិន' : 'Paused')}</span>
            </button>

            {/* Sound Alert Toggle */}
            <button 
              onClick={() => setSoundEnabled(!soundEnabled)}
              title={soundEnabled ? 'Sound alerts enabled' : 'Sound alerts muted'}
              className="p-2 rounded-lg border border-gray-200 text-gray-600 hover:bg-gray-100 transition"
            >
              {soundEnabled ? <Volume2 className="w-4 h-4 text-brand-700" /> : <VolumeX className="w-4 h-4 text-gray-400" />}
            </button>

            {/* Language Switch */}
            <div className="flex bg-gray-100 p-1 rounded-lg text-xs font-semibold">
              <button 
                onClick={() => setLang('km')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'km' ? 'bg-brand-700 text-white shadow-sm' : 'text-gray-600'}`}
              >
                ខ្មែរ
              </button>
              <button 
                onClick={() => setLang('en')}
                className={`px-2.5 py-1 rounded-md transition ${lang === 'en' ? 'bg-brand-700 text-white shadow-sm' : 'text-gray-600'}`}
              >
                EN
              </button>
            </div>
          </div>
        </div>
      </header>

      {/* Main Container */}
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6 w-full flex-1 flex flex-col md:flex-row gap-6">
        {/* Sidebar Nav */}
        <nav className="w-full md:w-60 shrink-0 space-y-1">
          <button 
            onClick={() => setActiveTab('orders')}
            className={`w-full flex items-center justify-between px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'orders' 
                ? 'bg-brand-700 text-white shadow-sm' 
                : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <div className="flex items-center gap-2.5">
              <ShoppingBag className="w-4 h-4" />
              <span>{lang === 'km' ? 'ការកុម្ម៉ង់' : 'Live Orders'}</span>
            </div>
            {pendingCount > 0 && (
              <span className={`px-2 py-0.5 rounded-full text-xs font-bold ${
                activeTab === 'orders' ? 'bg-white text-brand-700' : 'bg-red-500 text-white'
              }`}>
                {pendingCount}
              </span>
            )}
          </button>

          <button 
            onClick={() => setActiveTab('menu')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'menu' 
                ? 'bg-brand-700 text-white shadow-sm' 
                : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <ChefHat className="w-4 h-4" />
            <span>{lang === 'km' ? 'បញ្ជីម្ហូប & តម្លៃ' : 'Menu & Pricing'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('hours')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'hours' 
                ? 'bg-brand-700 text-white shadow-sm' 
                : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <Clock className="w-4 h-4" />
            <span>{lang === 'km' ? 'ម៉ោងបើកលក់' : 'Business Hours'}</span>
          </button>

          <button 
            onClick={() => setActiveTab('profile')}
            className={`w-full flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-sm font-semibold transition ${
              activeTab === 'profile' 
                ? 'bg-brand-700 text-white shadow-sm' 
                : 'text-gray-700 hover:bg-gray-100'
            }`}
          >
            <Store className="w-4 h-4" />
            <span>{lang === 'km' ? 'ព័ត៌មានហាង' : 'Shop Profile'}</span>
          </button>

          {/* Direct Settlement Badge */}
          <div className="mt-8 p-3.5 bg-brand-50 border border-brand-100 rounded-2xl text-xs space-y-1.5">
            <div className="flex items-center gap-1.5 text-brand-900 font-bold">
              <CheckCircle2 className="w-4 h-4 text-brand-700" />
              <span>{lang === 'km' ? 'គោលការណ៍គ្មានកាត់កម្រៃ' : '0% Commission Guarantee'}</span>
            </div>
            <p className="text-gray-600 leading-relaxed text-[11px]">
              {lang === 'km' 
                ? 'ប្រាក់ថ្លៃទំនិញ ១០០% ត្រូវប្រគល់ជូនហាងផ្ទាល់ដោយអ្នកដឹកជញ្ជូន ឬអតិថិជន។ វេទិកាមិនកាត់កម្រៃជើងសារឡើយ។' 
                : '100% of product revenue belongs to you. Paid directly by customer/driver.'}
            </p>
          </div>
        </nav>

        {/* Content Area */}
        <main className="flex-1 space-y-6">
          {activeTab === 'orders' && (
            <div className="space-y-4">
              {/* Summary Stats */}
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm flex items-center justify-between">
                  <div>
                    <span className="text-xs text-gray-500 font-medium">
                      {lang === 'km' ? 'ត្រូវទទួល' : 'Pending Orders'}
                    </span>
                    <p className="text-2xl font-bold text-amber-600">{pendingCount}</p>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-amber-50 text-amber-600 flex items-center justify-center">
                    <Bell className="w-5 h-5" />
                  </div>
                </div>

                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm flex items-center justify-between">
                  <div>
                    <span className="text-xs text-gray-500 font-medium">
                      {lang === 'km' ? 'កំពុងចម្អិន' : 'In Preparation'}
                    </span>
                    <p className="text-2xl font-bold text-blue-600">
                      {orders.filter(o => o.status === 'preparing').length}
                    </p>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-blue-50 text-blue-600 flex items-center justify-center">
                    <ChefHat className="w-5 h-5" />
                  </div>
                </div>

                <div className="bg-white border border-gray-200 rounded-2xl p-4 shadow-sm flex items-center justify-between">
                  <div>
                    <span className="text-xs text-gray-500 font-medium">
                      {lang === 'km' ? 'ចំណូលលក់ថ្ងៃនេះ' : "Today's Gross Sales"}
                    </span>
                    <p className="text-2xl font-bold text-brand-700">36,000 ៛ ($9.00)</p>
                  </div>
                  <div className="w-10 h-10 rounded-xl bg-teal-50 text-brand-700 flex items-center justify-center">
                    <TrendingUp className="w-5 h-5" />
                  </div>
                </div>
              </div>

              {/* Orders List */}
              <div className="space-y-4">
                {orders.map(order => (
                  <div 
                    key={order.id} 
                    className={`bg-white rounded-2xl border transition shadow-sm overflow-hidden ${
                      order.status === 'pending' 
                        ? 'border-2 border-brand-700 ring-2 ring-brand-100' 
                        : 'border-gray-200'
                    }`}
                  >
                    {/* Order Header */}
                    <div className="px-5 py-3.5 bg-gray-50 border-b border-gray-100 flex flex-wrap items-center justify-between gap-3">
                      <div className="flex items-center gap-3">
                        <span className="font-mono font-bold text-sm text-gray-900">{order.orderNumber}</span>
                        <span className="text-xs text-gray-500">{order.createdAt}</span>
                        {order.status === 'pending' && (
                          <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-amber-100 text-amber-800 border border-amber-200 animate-pulse">
                            {lang === 'km' ? 'រង់ចាំការយល់ព្រម' : 'Awaiting Acceptance'}
                          </span>
                        )}
                        {order.status === 'preparing' && (
                          <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-blue-100 text-blue-800 border border-blue-200">
                            {lang === 'km' ? 'កំពុងចម្អិន' : 'Preparing'}
                          </span>
                        )}
                        {order.status === 'ready' && (
                          <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-emerald-100 text-emerald-800 border border-emerald-200">
                            {lang === 'km' ? 'រួចរាល់សម្រាប់អ្នកដឹក' : 'Ready for Pickup'}
                          </span>
                        )}
                      </div>

                      <div className="text-right">
                        <span className="text-xs text-gray-500 block">{lang === 'km' ? 'ថ្លៃទំនិញសរុប' : 'Product Total'}:</span>
                        <span className="font-bold text-brand-800 text-sm">
                          {order.subtotalKhr.toLocaleString()} ៛ (${order.subtotalUsd.toFixed(2)})
                        </span>
                      </div>
                    </div>

                    {/* Order Details */}
                    <div className="p-5 space-y-4">
                      {/* Customer & Driver info */}
                      <div className="flex flex-wrap items-center justify-between text-xs text-gray-600 gap-2 pb-3 border-b border-gray-100">
                        <div className="flex items-center gap-2">
                          <span className="font-semibold text-gray-800">{lang === 'km' ? 'អតិថិជន' : 'Customer'}:</span>
                          <span>{order.customerName}</span>
                          <span className="text-gray-400">|</span>
                          <span className="flex items-center gap-1 text-brand-700">
                            <PhoneCall className="w-3 h-3" />
                            {order.customerPhone}
                          </span>
                        </div>

                        {order.assignedDriver && (
                          <div className="flex items-center gap-1.5 bg-emerald-50 text-emerald-800 px-2.5 py-1 rounded-lg border border-emerald-200">
                            <PackageCheck className="w-3.5 h-3.5" />
                            <span>{lang === 'km' ? 'អ្នកដឹក' : 'Driver'}: <strong>{order.assignedDriver.name}</strong> ({order.assignedDriver.plateNumber})</span>
                          </div>
                        )}
                      </div>

                      {/* Items */}
                      <div className="space-y-2">
                        {order.items.map(item => (
                          <div key={item.id} className="flex justify-between items-center text-sm py-1">
                            <div className="flex items-center gap-2">
                              <span className="w-6 h-6 rounded-md bg-gray-100 text-gray-800 flex items-center justify-center text-xs font-bold">
                                {item.quantity}x
                              </span>
                              <span className="font-medium text-gray-900">
                                {lang === 'km' ? item.nameKm : item.nameEn}
                              </span>
                            </div>
                            <span className="text-gray-700 font-semibold text-xs">
                              {item.priceKhr.toLocaleString()} ៛ (${item.priceUsd.toFixed(2)})
                            </span>
                          </div>
                        ))}
                      </div>

                      {order.notes && (
                        <div className="p-3 bg-amber-50 rounded-xl border border-amber-200 text-xs text-amber-900 flex items-start gap-2">
                          <AlertCircle className="w-4 h-4 shrink-0 mt-0.5 text-amber-600" />
                          <div>
                            <strong className="block font-semibold">{lang === 'km' ? 'សម្គាល់ពីអតិថិជន' : 'Customer Note'}:</strong>
                            <span>{order.notes}</span>
                          </div>
                        </div>
                      )}

                      {/* Actions */}
                      <div className="pt-2 flex flex-wrap items-center justify-end gap-3">
                        {order.status === 'pending' && (
                          <>
                            <button 
                              onClick={() => handleRejectOrder(order.id)}
                              className="px-4 py-2 bg-white border border-red-300 text-red-600 hover:bg-red-50 rounded-xl text-xs font-bold transition flex items-center gap-1.5"
                            >
                              <XCircle className="w-4 h-4" />
                              <span>{lang === 'km' ? 'បដិសេធ' : 'Reject'}</span>
                            </button>
                            <button 
                              onClick={() => handleAcceptOrder(order.id)}
                              className="px-5 py-2.5 bg-brand-700 hover:bg-brand-800 text-white rounded-xl text-xs font-bold transition flex items-center gap-1.5 shadow-sm"
                            >
                              <CheckCircle2 className="w-4 h-4" />
                              <span>{lang === 'km' ? 'យល់ព្រមទទួល & ចម្អិន' : 'Accept & Cook'}</span>
                            </button>
                          </>
                        )}

                        {order.status === 'preparing' && (
                          <button 
                            onClick={() => handleMarkReady(order.id)}
                            className="px-5 py-2.5 bg-emerald-700 hover:bg-emerald-800 text-white rounded-xl text-xs font-bold transition flex items-center gap-1.5 shadow-sm"
                          >
                            <PackageCheck className="w-4 h-4" />
                            <span>{lang === 'km' ? 'រួចរាល់សម្រាប់ប្រគល់' : 'Mark Ready for Driver'}</span>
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
            <div className="bg-white rounded-2xl border border-gray-200 p-6 space-y-4 shadow-sm">
              <h2 className="font-heading font-bold text-lg text-gray-900">
                {lang === 'km' ? 'គ្រប់គ្រងមុខទំនិញ និងតម្លៃ' : 'Product & Price Management'}
              </h2>
              <p className="text-xs text-gray-500">
                {lang === 'km' ? 'តម្លៃត្រូវបានបង្ហាញទាំងប្រាក់រៀល និងដុល្លារ ត្រឹមត្រូវតាមច្បាប់' : 'Display prices in both KHR and USD.'}
              </p>
              {/* Product items table */}
              <div className="border border-gray-200 rounded-xl overflow-hidden text-xs">
                <table className="min-w-full divide-y divide-gray-200">
                  <thead className="bg-gray-50 font-semibold text-gray-600">
                    <tr>
                      <th className="px-4 py-3 text-left">មុខទំនិញ (Product)</th>
                      <th className="px-4 py-3 text-left">តម្លៃរៀល (KHR)</th>
                      <th className="px-4 py-3 text-left">តម្លៃដុល្លារ (USD)</th>
                      <th className="px-4 py-3 text-center">ស្ថានភាព</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-100 font-medium">
                    <tr>
                      <td className="px-4 py-3">គុយទាវសាច់គោពិសេស (Special Beef Noodle)</td>
                      <td className="px-4 py-3 font-bold text-gray-900">14,000 ៛</td>
                      <td className="px-4 py-3 text-gray-600">$3.50</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-800 font-bold text-[11px]">មានលក់ (In Stock)</span>
                      </td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3">កាហ្វេទឹកដោះគោក្តៅ (Hot Milk Coffee)</td>
                      <td className="px-4 py-3 font-bold text-gray-900">6,000 ៛</td>
                      <td className="px-4 py-3 text-gray-600">$1.50</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded-full bg-emerald-100 text-emerald-800 font-bold text-[11px]">មានលក់ (In Stock)</span>
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {activeTab === 'hours' && (
            <div className="bg-white rounded-2xl border border-gray-200 p-6 space-y-4 shadow-sm">
              <h2 className="font-heading font-bold text-lg text-gray-900">
                {lang === 'km' ? 'ម៉ោងប្រតិបត្តិការហាង' : 'Shop Operating Hours'}
              </h2>
              <p className="text-xs text-gray-500">
                {lang === 'km' ? 'កំណត់ម៉ោងបើកនិងបិទទ្វារស្វ័យប្រវត្តិតាមថ្ងៃនីមួយៗ' : 'Automatic open and closing schedule.'}
              </p>
              <div className="space-y-2 text-xs">
                <div className="flex justify-between p-3 bg-gray-50 rounded-xl border border-gray-100">
                  <span className="font-semibold text-gray-800">ចន្ទ - អាទិត្យ (Mon - Sun):</span>
                  <span className="font-bold text-brand-700">6:30 AM – 8:30 PM</span>
                </div>
              </div>
            </div>
          )}

          {activeTab === 'profile' && (
            <div className="bg-white rounded-2xl border border-gray-200 p-6 space-y-4 shadow-sm">
              <h2 className="font-heading font-bold text-lg text-gray-900">
                {lang === 'km' ? 'ព័ត៌មានអាជីវកម្ម និងទីតាំង' : 'Merchant Business Profile'}
              </h2>
              <div className="space-y-3 text-xs">
                <div>
                  <label className="text-gray-500 block mb-1">ឈ្មោះហាង (Store Name):</label>
                  <p className="font-bold text-gray-900">គុយទាវភ្នំពេញ សាខាបឹងកេងកង (BKK1)</p>
                </div>
                <div>
                  <label className="text-gray-500 block mb-1">លេខទូរស័ព្ទទាក់ទង (Contact Phone):</label>
                  <p className="font-bold text-gray-900">+855 12 889 911</p>
                </div>
                <div>
                  <label className="text-gray-500 block mb-1">អាសយដ្ឋាន (Address):</label>
                  <p className="font-bold text-gray-900">ផ្ទះលេខ 24, ផ្លូវ 310, សង្កាត់បឹងកេងកង 1, ខណ្ឌបឹងកេងកង, រាជធានីភ្នំពេញ</p>
                </div>
              </div>
            </div>
          )}
        </main>
      </div>
    </div>
  );
}

