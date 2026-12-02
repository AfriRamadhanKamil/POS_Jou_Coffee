import { useEffect, useMemo, useState } from 'react'
import { io } from 'socket.io-client'
import {
  createQrOrder,
  getErrorMessage,
  getMenu,
  getOrderStatus,
  type MenuItem,
  type Modifier,
  type ModifierGroup,
  type OrderStatus,
  type PublicMenu,
} from './api'
import './App.css'

type CartLine = {
  menu: MenuItem
  variantId: string
  temperatureType: 'HOT' | 'ICED'
  modifierIds: string[]
  quantity: number
}

const currency = new Intl.NumberFormat('id-ID', {
  style: 'currency',
  currency: 'IDR',
  maximumFractionDigits: 0,
})

function readTableToken(): string {
  const pathParts = window.location.pathname.split('/').filter(Boolean)
  const pathToken = pathParts[0] === 'qr' ? pathParts[1] : pathParts[0]
  return new URLSearchParams(window.location.search).get('token') || pathToken || ''
}

function App() {
  const token = readTableToken()
  const [menu, setMenu] = useState<PublicMenu | null>(null)
  const [loading, setLoading] = useState(Boolean(token))
  const [isOnline, setIsOnline] = useState(navigator.onLine)
  const [loadError, setLoadError] = useState('')
  const [refreshError, setRefreshError] = useState('')
  const [cart, setCart] = useState<CartLine[]>([])
  const [editingMenu, setEditingMenu] = useState<MenuItem | null>(null)
  const [selectedVariant, setSelectedVariant] = useState('')
  const [selectedTemperature, setSelectedTemperature] = useState<'HOT' | 'ICED'>('HOT')
  const [selectedModifiers, setSelectedModifiers] = useState<string[]>([])
  const [customerName, setCustomerName] = useState('')
  const [customerPhone, setCustomerPhone] = useState('')
  const [orderType, setOrderType] = useState<
    'DINE_IN' | 'TAKE_AWAY' | 'DELIVERY'
  >('TAKE_AWAY')
  const [submitting, setSubmitting] = useState(false)
  const [checkoutError, setCheckoutError] = useState('')
  const [order, setOrder] = useState<OrderStatus | null>(null)
  const [orderError, setOrderError] = useState('')

  useEffect(() => {
    const updateOnline = () => setIsOnline(navigator.onLine)
    window.addEventListener('online', updateOnline)
    window.addEventListener('offline', updateOnline)
    return () => {
      window.removeEventListener('online', updateOnline)
      window.removeEventListener('offline', updateOnline)
    }
  }, [])

  useEffect(() => {
    let active = true
    if (!token) return

    getMenu(token)
      .then((result) => {
        if (active) setMenu(result)
      })
      .catch((error: unknown) => {
        if (active) setLoadError(getErrorMessage(error))
      })
      .finally(() => {
        if (active) setLoading(false)
      })

    return () => {
      active = false
    }
  }, [token])

  const orderId = order?.id
  const paymentStatus = order?.payment_status
  const orderStatus = order?.status
  useEffect(() => {
    if (!token) return
    let active = true

    const configuredApiUrl = import.meta.env.VITE_API_BASE_URL
    const serverOrigin = configuredApiUrl?.startsWith('http')
      ? new URL(configuredApiUrl).origin
      : window.location.origin
    const socket = io(`${serverOrigin}/public`, { transports: ['websocket'] })

    const refreshMenu = () => {
      void getMenu(token)
        .then((updatedMenu) => {
          if (!active) return
          setMenu(updatedMenu)
          setCart((current) =>
            current.map((line) => {
              const updatedItem = updatedMenu.categories
                .flatMap((category) => category.menus)
                .find((item) => item.id === line.menu.id)
              return updatedItem ? { ...line, menu: updatedItem } : line
            }),
          )
          setRefreshError('')
        })
        .catch((error: unknown) => {
          if (active) {
            setRefreshError(`Menu belum berhasil diperbarui. ${getErrorMessage(error)}`)
          }
        })
    }

    socket.on('connect', () => {
      refreshMenu()
      if (orderId) socket.emit('watch_order', { order_id: orderId })
    })
    socket.on('menu_changed', refreshMenu)
    socket.on('order_updated', (payload: { order_id?: string }) => {
      if (!active || !orderId || payload.order_id !== orderId) return
      void getOrderStatus(orderId)
        .then((status) => {
          if (!active) return
          setOrder(status)
          if (status.payment_status === 'PAID') setOrderError('')
        })
        .catch((error: unknown) => {
          if (active) {
            setOrderError(`Status pesanan belum dapat diperbarui. ${getErrorMessage(error)}`)
          }
        })
    })
    socket.on('watch_error', (payload: { message?: string }) => {
      if (active) {
        setOrderError(payload.message || 'Pembaruan status pesanan tidak tersedia.')
      }
    })

    return () => {
      active = false
      socket.disconnect()
    }
  }, [token, orderId])

  useEffect(() => {
    if (
      !orderId ||
      paymentStatus === 'PAID' ||
      orderStatus === 'REJECTED' ||
      orderStatus === 'EXPIRED' ||
      orderStatus === 'CANCELLED'
    ) return
    const timer = window.setInterval(() => {
      getOrderStatus(orderId)
        .then((status) => {
          setOrder(status)
        if (status.payment_status === 'PAID') setOrderError('')
        })
        .catch((error: unknown) => {
        setOrderError(`Status pesanan belum dapat diperbarui. ${getErrorMessage(error)}`)
        })
    }, 30000)
    return () => window.clearInterval(timer)
  }, [orderId, paymentStatus, orderStatus])

  const total = useMemo(
    () =>
      cart.reduce((sum, line) => {
        const variant = line.menu.variants.find((item) => item.id === line.variantId)
        const modifiers =
          menu?.modifier_groups
            .flatMap((group) => group.modifiers)
            .filter((modifier) => line.modifierIds.includes(modifier.id))
            .reduce((sumPrice, modifier) => sumPrice + modifier.price, 0) ?? 0
        return sum + (line.menu.base_price + (variant?.price_adjustment ?? 0) + modifiers) * line.quantity
      }, 0),
    [cart, menu],
  )

  function openMenuOptions(item: MenuItem) {
    setEditingMenu(item)
    setSelectedVariant(item.variants[0]?.id ?? '')
    setSelectedTemperature(item.temperature_type === 'ICED_ONLY' ? 'ICED' : 'HOT')
    setSelectedModifiers([])
  }

  function toggleModifier(group: ModifierGroup, modifier: Modifier) {
    setSelectedModifiers((current) => {
      const selected = current.includes(modifier.id)
        ? current.filter((id) => id !== modifier.id)
        : group.max_selection > 0 &&
            current.filter((id) =>
              group.modifiers.some((option) => option.id === id),
            ).length >= group.max_selection
          ? current
          : [...current, modifier.id]
      return selected
    })
  }

  function addItem() {
    if (!editingMenu) return
    const missingRequired = menu?.modifier_groups.some((group) => {
      const count = group.modifiers.filter((modifier) =>
        selectedModifiers.includes(modifier.id),
      ).length
      return group.is_required && count < group.min_selection
    })
    if (missingRequired) {
      setCheckoutError('Pilih opsi yang wajib sebelum menambahkan menu.')
      return
    }

    const line: CartLine = {
      menu: editingMenu,
      variantId: selectedVariant,
      temperatureType: selectedTemperature,
      modifierIds: selectedModifiers,
      quantity: 1,
    }
    setCart((current) => {
      const existing = current.find(
        (item) =>
          item.menu.id === line.menu.id &&
          item.variantId === line.variantId &&
          item.temperatureType === line.temperatureType &&
          [...item.modifierIds].sort().join(',') === [...line.modifierIds].sort().join(','),
      )
      if (!existing) return [...current, line]
      return current.map((item) =>
        item === existing ? { ...item, quantity: item.quantity + 1 } : item,
      )
    })
    setCheckoutError('')
    setEditingMenu(null)
  }

  function updateQuantity(index: number, delta: number) {
    setCart((current) =>
      current
        .map((item, itemIndex) =>
          itemIndex === index
            ? { ...item, quantity: item.quantity + delta }
            : item,
        )
        .filter((item) => item.quantity > 0),
    )
  }

  async function submitOrder(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!token || !cart.length || orderType === 'DELIVERY') return
    if (!customerName.trim()) {
      setCheckoutError('Nama Pelanggan wajib diisi.')
      return
    }
    setSubmitting(true)
    setCheckoutError('')
    setOrderError('')
    try {
      const created = await createQrOrder(token, {
        customer_name: customerName.trim(),
        ...(customerPhone.trim()
          ? { customer_phone: customerPhone.trim() }
          : {}),
        order_type: orderType,
        items: cart.map((line) => ({
          menu_id: line.menu.id,
          item_name: line.menu.name,
          quantity: line.quantity,
          temperature_type: line.temperatureType,
          ...(line.variantId ? { variant_id: line.variantId } : {}),
          modifier_ids: line.modifierIds,
        })),
      })
      setCart([])
      const initialOrder: OrderStatus = {
        id: created.order_id,
        order_no: created.order_no,
        status: created.status,
        payment_status: 'UNPAID',
        customer_name: customerName.trim(),
        order_type: orderType,
        total: created.total,
      }
      setOrder(initialOrder)
    } catch (error) {
      setCheckoutError(getErrorMessage(error))
    } finally {
      setSubmitting(false)
    }
  }

  if (!token) {
    return (
      <main className="center-state">
        <div className="state-icon">!</div>
        <h1>QR menu tidak valid</h1>
        <p>Silakan pindai QR menu yang tersedia atau minta bantuan kasir.</p>
      </main>
    )
  }
  if (loading) {
    return <main className="center-state"><span className="spinner" /><p>Memuat menu...</p></main>
  }
  if (loadError || !menu) {
    return (
      <main className="center-state">
        <div className="state-icon">!</div>
        <h1>Menu belum tersedia</h1>
        <p>{loadError || 'Silakan minta bantuan kasir.'}</p>
        <button className="button secondary" onClick={() => window.location.reload()}>Coba lagi</button>
      </main>
    )
  }
  if (order) {
    return (
      <main className="status-page">
        <header className="brand-header"><div className="brand-mark">J</div><div><strong>Jou Coffee</strong><small>Pesanan menu QR</small></div></header>
        <section className="status-card">
          <div className="state-icon success">✓</div>
          <p className="eyebrow">NOMOR PESANAN</p>
          <h1>{order.order_no}</h1>
          <div className="status-pill">{statusLabel(order.status, order.payment_status)}</div>
          <p className="status-copy">{statusDescription(order.status, order.payment_status)}</p>
          <strong className="status-total">{currency.format(order.total)}</strong>
          {orderError && <p className="inline-error">{orderError}</p>}
          {order.status === 'REJECTED' && <p className="inline-error">Pesanan ditolak. Silakan hubungi kasir untuk bantuan.</p>}
          <button className="button primary wide" onClick={() => { setOrder(null); setOrderError('') }}>Kembali ke menu</button>
        </section>
      </main>
    )
  }

  return (
    <div className="page">
      <header className="brand-header">
        <div className="brand-mark">J</div>
        <div><strong>Jou Coffee</strong><small>Menu digital · Pesan dan bayar di kasir</small></div>
        <span className={`online-indicator ${isOnline ? '' : 'offline'}`}><i /> {isOnline ? 'Online' : 'Offline'}</span>
      </header>
      {!isOnline && <p className="offline-banner">Koneksi terputus. QR menu memerlukan internet; silakan hubungi kasir untuk memesan.</p>}
      {refreshError && <p className="offline-banner">{refreshError}</p>}
      <section className="welcome">
        <p className="eyebrow">SELAMAT DATANG</p>
        <h1>Temukan kopi<br />favoritmu.</h1>
        <p>Dibuat dengan sepenuh hati, untuk menemani harimu.</p>
      </section>
      <main className="menu-layout">
        <section className="menu-list">
          {menu.categories.map((category) => (
            <section className="category" key={category.id}>
              <div className="section-heading"><h2>{category.name}</h2><span>{category.menus.length} menu</span></div>
              <div className="menu-grid">
                {category.menus.map((item) => (
                  <article className={`menu-card ${!item.is_available ? 'unavailable' : ''}`} key={item.id}>
                    <div className="menu-art">
                      <span>☕</span>
                      {!item.is_available && <label>Habis</label>}
                    </div>
                    <div className="menu-card-content">
                      <h3>{item.name}</h3>
                      <p>{item.description || (item.variants.length ? `${item.variants.length} pilihan ukuran` : 'Freshly brewed for you')}</p>
                      <div className="menu-card-bottom"><strong>{currency.format(item.base_price)}</strong>
                        <button aria-label={`Tambah ${item.name} ke keranjang`} disabled={!item.is_available} onClick={() => openMenuOptions(item)}>Tambah</button>
                      </div>
                    </div>
                  </article>
                ))}
              </div>
            </section>
          ))}
        </section>
        <aside className="checkout-panel">
          <div className="section-heading"><h2>Keranjang</h2><span>{cart.reduce((sum, item) => sum + item.quantity, 0)} item</span></div>
          {cart.length === 0 ? <div className="empty-cart"><span>🛍</span><p>Keranjangmu masih kosong.</p><small>Pilih menu favorit untuk memulai.</small></div> : (
            <ul className="cart-list">
              {cart.map((line, index) => {
                const variant = line.menu.variants.find((item) => item.id === line.variantId)
                return <li key={`${line.menu.id}-${line.variantId}-${index}`}>
                  <div className="cart-info"><strong>{line.menu.name}</strong><small>{line.temperatureType === 'HOT' ? 'Hot' : 'Iced'} · {variant?.name || 'Regular'}</small><b>{currency.format(line.menu.base_price + (variant?.price_adjustment ?? 0) + (menu?.modifier_groups.flatMap((group) => group.modifiers).filter((modifier) => line.modifierIds.includes(modifier.id)).reduce((sum, modifier) => sum + modifier.price, 0) ?? 0))}</b></div>
                  <div className="quantity"><button aria-label="Kurangi jumlah" onClick={() => updateQuantity(index, -1)}>−</button><span>{line.quantity}</span><button aria-label="Tambah jumlah" onClick={() => updateQuantity(index, 1)}>+</button></div>
                </li>
              })}
            </ul>
          )}
          <form onSubmit={submitOrder}>
            <fieldset className="order-type-fieldset">
              <legend className="field-label">Kategori pesanan</legend>
              <div className="order-type-options">
                <label
                  className={`order-type-option ${orderType === 'DINE_IN' ? 'selected' : ''}`}
                >
                  <input
                    type="radio"
                    name="order_type"
                    value="DINE_IN"
                    checked={orderType === 'DINE_IN'}
                    onChange={() => setOrderType('DINE_IN')}
                  />
                  <span>Dine In</span>
                </label>
                <label
                  className={`order-type-option ${orderType === 'TAKE_AWAY' ? 'selected' : ''}`}
                >
                  <input
                    type="radio"
                    name="order_type"
                    value="TAKE_AWAY"
                    checked={orderType === 'TAKE_AWAY'}
                    onChange={() => setOrderType('TAKE_AWAY')}
                  />
                  <span>Take Away</span>
                </label>
                <label
                  className={`order-type-option ${orderType === 'DELIVERY' ? 'selected' : ''}`}
                >
                  <input
                    type="radio"
                    name="order_type"
                    value="DELIVERY"
                    checked={orderType === 'DELIVERY'}
                    onChange={() => setOrderType('DELIVERY')}
                  />
                  <span>Delivery</span>
                </label>
              </div>
            </fieldset>
            <label className="field-label" htmlFor="customer-name">Nama pelanggan</label>
            <input
              id="customer-name"
              aria-label="Nama Pelanggan"
              name="customer_name"
              placeholder="Nama Pelanggan"
              required
              value={customerName}
              onChange={(event) => setCustomerName(event.target.value)}
            />
            <label className="field-label" htmlFor="customer-phone">
              Nomor HP <small>(opsional)</small>
            </label>
            <input
              id="customer-phone"
              aria-label="Nomor HP (opsional)"
              name="customer_phone"
              type="tel"
              maxLength={32}
              placeholder="Nomor HP"
              value={customerPhone}
              onChange={(event) => setCustomerPhone(event.target.value)}
            />
            {checkoutError && <p className="inline-error">{checkoutError}</p>}
            <div className="total-row"><span>Total pesanan</span><strong>{currency.format(total)}</strong></div>
            {orderType === 'DELIVERY' ? (
              <div className="delivery-channel-list">
                <p className="secure-note">Pilih channel untuk melanjutkan pesanan delivery.</p>
                {(menu.delivery_channels ?? []).length ? (
                  (menu.delivery_channels ?? []).map((channel) => (
                    <a
                      className="button secondary wide delivery-channel-link"
                      href={channel.url}
                      key={channel.id}
                      rel="noreferrer"
                      onClick={(event) => {
                        if (!customerName.trim()) {
                          event.preventDefault()
                          setCheckoutError('Nama Pelanggan wajib diisi.')
                        }
                      }}
                    >
                      Pesan lewat {channel.name}
                    </a>
                  ))
                ) : (
                  <p className="inline-error">
                    Belum ada link delivery yang diatur. Silakan pesan langsung di kasir.
                  </p>
                )}
              </div>
            ) : (
              <>
                <button className="button primary wide" disabled={!cart.length || submitting || !isOnline}>
                  {submitting ? 'Mengirim pesanan...' : 'Kirim pesanan ke kasir'}
                </button>
                <small className="secure-note">Pembayaran dilakukan langsung di kasir.</small>
              </>
            )}
          </form>
        </aside>
      </main>
      {editingMenu && <MenuOptionsDialog
        menu={editingMenu}
        groups={menu.modifier_groups}
        selectedVariant={selectedVariant}
        selectedModifiers={selectedModifiers}
        selectedTemperature={selectedTemperature}
        onVariantChange={setSelectedVariant}
        onTemperatureChange={setSelectedTemperature}
        onToggleModifier={toggleModifier}
        onClose={() => setEditingMenu(null)}
        onAdd={addItem}
      />}
    </div>
  )
}

function MenuOptionsDialog({
  menu, groups, selectedVariant, selectedModifiers, selectedTemperature, onVariantChange, onTemperatureChange,
  onToggleModifier, onClose, onAdd,
}: {
  menu: MenuItem
  groups: ModifierGroup[]
  selectedVariant: string
  selectedModifiers: string[]
  selectedTemperature: 'HOT' | 'ICED'
  onVariantChange: (id: string) => void
  onTemperatureChange: (temperature: 'HOT' | 'ICED') => void
  onToggleModifier: (group: ModifierGroup, modifier: Modifier) => void
  onClose: () => void
  onAdd: () => void
}) {
  const variant = menu.variants.find((item) => item.id === selectedVariant)
  return (
    <div className="dialog-backdrop" role="presentation" onClick={onClose}>
      <section className="options-dialog" role="dialog" aria-modal="true" aria-labelledby="options-title" onClick={(event) => event.stopPropagation()}>
        <button className="dialog-close" aria-label="Tutup" onClick={onClose}>×</button>
        <p className="eyebrow">SESUAIKAN PESANAN</p><h2 id="options-title">{menu.name}</h2>
        {menu.temperature_type === 'PILIHAN' && (
          <fieldset>
            <legend>Tipe Suhu</legend>
            {(['HOT', 'ICED'] as const).map((temperature) => (
              <label className="choice-row" key={temperature}>
                <input
                  type="radio"
                  name="temperature"
                  checked={selectedTemperature === temperature}
                  onChange={() => onTemperatureChange(temperature)}
                />
                <span>{temperature === 'HOT' ? 'Hot' : 'Iced'}</span>
              </label>
            ))}
          </fieldset>
        )}
        {menu.temperature_type !== 'PILIHAN' && (
          <p><strong>{menu.temperature_type === 'ICED_ONLY' ? 'Iced' : 'Hot'}</strong></p>
        )}
        {menu.variants.length > 0 && <fieldset><legend>Pilihan ukuran</legend>{menu.variants.map((item) => <label className="choice-row" key={item.id}><input type="radio" name="variant" checked={selectedVariant === item.id} onChange={() => onVariantChange(item.id)} /><span>{item.name}</span><small>{item.price_adjustment > 0 ? `+${currency.format(item.price_adjustment)}` : ''}</small></label>)}</fieldset>}
        {groups.map((group) => <fieldset key={group.id}><legend>{group.name}{group.is_required && <small> · Wajib</small>}</legend>{group.modifiers.map((modifier) => <label className="choice-row" key={modifier.id}><input type="checkbox" checked={selectedModifiers.includes(modifier.id)} onChange={() => onToggleModifier(group, modifier)} /><span>{modifier.name}</span><small>{modifier.price ? `+${currency.format(modifier.price)}` : 'Gratis'}</small></label>)}</fieldset>)}
        <div className="dialog-footer"><strong>{currency.format(menu.base_price + (variant?.price_adjustment ?? 0))}</strong><button className="button primary" onClick={onAdd}>Tambah ke pesanan</button></div>
      </section>
    </div>
  )
}

function statusLabel(status: string, paymentStatus: string): string {
  if (paymentStatus === 'PAID') return 'Pembayaran berhasil'
  if (status === 'PENDING_APPROVAL') return 'Menunggu pembayaran di kasir'
  if (status === 'AWAITING_PAYMENT') return 'Menunggu pembayaran'
  if (status === 'APPROVED') return 'Pesanan diterima'
  if (status === 'PREPARING') return 'Sedang disiapkan'
  if (status === 'READY') return 'Pesanan siap'
  if (status === 'COMPLETED') return 'Pesanan selesai'
  return status.replaceAll('_', ' ')
}

function statusDescription(status: string, paymentStatus: string): string {
  if (paymentStatus === 'PAID') return 'Terima kasih! Pembayaranmu sudah dikonfirmasi.'
  if (status === 'PENDING_APPROVAL') return 'Pesanan sudah dikirim ke kasir. Silakan selesaikan pembayaran di kasir.'
  if (status === 'READY') return 'Pesananmu sudah siap. Silakan ambil di kasir.'
  if (status === 'PREPARING') return 'Barista kami sedang menyiapkan pesananmu.'
  return 'Pantau halaman ini untuk melihat perkembangan pesanan.'
}

export default App
