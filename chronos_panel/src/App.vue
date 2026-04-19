<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import TemplateEditor from './components/TemplateEditor.vue'

const API_BASE = 'https://rima-nummulitic-chuffily.ngrok-free.dev/api'

// Base data model matching Flutter's CameraTemplate class
const createDefaultTemplate = (id, name) => ({
  id,
  name,
  boxColor: '#1C1C1E',
  accentColor: '#3B82F6',
  textColor: '#FFFFFF',
  picColor: '#FFD700',
  boxOpacity: 0.95,
  showMap: true,
  showLogo: true,
  showTimestamp: true,
  showAddress: true,
  showCoordinates: true,
  showPIC: true,
  showWeather: false,
  showSignature: false,
  showVideoWatermark: false,
  boxGradient: '',
  dynamicFields: [],
  customTexts: [],
  headerPos: { x: 16, y: 16, rotation: 0 },
  bodyPos: { x: 16, y: 340, rotation: 0 }
})

const templates = ref([])
const activeIndex = ref(0)
const draftTemplate = ref(createDefaultTemplate('0', 'Loading...'))
const isLoading = ref(true)
const isSaving = ref(false)
const saveStatus = ref('')

// Toast Notification State
const toast = ref({
  show: false,
  message: '',
  type: 'success'
})

const showToast = (message, type = 'success') => {
  console.log('Triggering toast:', message, type)
  toast.value.show = true
  toast.value.message = message
  toast.value.type = type
  
  setTimeout(() => {
    toast.value.show = false
  }, 4000)
}

// Convert API response (snake_case JSON strings) to our camelCase flat object
const apiToLocal = (tpl) => ({
  id: tpl.id,
  name: tpl.name,
  isActive: tpl.is_active,
  boxColor: tpl.box_color || '#1C1C1E',
  accentColor: tpl.accent_color || '#3B82F6',
  textColor: tpl.text_color || '#FFFFFF',
  picColor: tpl.pic_color || '#FFD700',
  boxOpacity: tpl.box_opacity ?? 0.95,
  showMap: tpl.show_map ?? true,
  showLogo: tpl.show_logo ?? true,
  showTimestamp: tpl.show_timestamp ?? true,
  showAddress: tpl.show_address ?? true,
  showCoordinates: tpl.show_coordinates ?? true,
  showPIC: tpl.show_pic ?? true,
  showWeather: tpl.show_weather ?? false,
  showSignature: tpl.show_signature ?? false,
  showVideoWatermark: tpl.show_video_watermark ?? false,
  boxGradient: tpl.box_gradient || '',
  logoUrl: tpl.logo_url || '',
  dynamicFields: (() => { try { return JSON.parse(tpl.dynamic_fields || '[]') } catch { return [] } })(),
  customTexts: (() => { try { return JSON.parse(tpl.custom_texts || '[]') } catch { return [] } })(),
  headerPos: (() => { try { return JSON.parse(tpl.header_pos || '{}') } catch { return { x: 16, y: 16, rotation: 0 } } })(),
  bodyPos: (() => { try { return JSON.parse(tpl.body_pos || '{}') } catch { return { x: 16, y: 340, rotation: 0 } } })(),
})

// Convert our local object back to API format (snake_case with JSON strings)
const localToApi = (tpl) => ({
  id: tpl.id,
  name: tpl.name,
  is_active: tpl.isActive || false,
  box_color: tpl.boxColor,
  accent_color: tpl.accentColor,
  text_color: tpl.textColor,
  pic_color: tpl.picColor,
  box_opacity: tpl.boxOpacity,
  show_map: tpl.showMap,
  show_logo: tpl.showLogo,
  show_timestamp: tpl.showTimestamp,
  show_address: tpl.showAddress,
  show_coordinates: tpl.showCoordinates,
  show_pic: tpl.showPIC,
  show_weather: tpl.showWeather,
  show_signature: tpl.showSignature,
  show_video_watermark: tpl.showVideoWatermark,
  box_gradient: tpl.boxGradient,
  logo_url: tpl.logoUrl || '',
  dynamic_fields: JSON.stringify(tpl.dynamicFields || []),
  custom_texts: JSON.stringify(tpl.customTexts || []),
  header_pos: JSON.stringify(tpl.headerPos || { x: 16, y: 16, rotation: 0 }),
  body_pos: JSON.stringify(tpl.bodyPos || { x: 16, y: 340, rotation: 0 }),
})

// Fetch all templates from Golang API
const fetchTemplates = async () => {
  try {
    isLoading.value = true
    const res = await fetch(`${API_BASE}/templates`, {
      headers: { 'ngrok-skip-browser-warning': 'true' }
    })
    const data = await res.json()
    templates.value = data.map(apiToLocal)
    if (templates.value.length > 0) {
      draftTemplate.value = { ...templates.value[0] }
      activeIndex.value = 0
    }
  } catch (err) {
    console.error('Failed to fetch templates:', err)
    // Fallback to defaults if API is down
    templates.value = [createDefaultTemplate('1', 'Modern Blue')]
    draftTemplate.value = { ...templates.value[0] }
  } finally {
    isLoading.value = false
  }
}

const selectTemplate = (index) => {
  activeIndex.value = index
  draftTemplate.value = { ...templates.value[index] }
}

const addNewTemplate = async () => {
  const newTpl = createDefaultTemplate('', 'New Template')

  try {
    const res = await fetch(`${API_BASE}/templates`, {
      method: 'POST',
      headers: { 
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true'
      },
      body: JSON.stringify(localToApi(newTpl))
    })
    const created = await res.json()
    const localTpl = apiToLocal(created)
    templates.value.push(localTpl)
    selectTemplate(templates.value.length - 1)
  } catch (err) {
    console.error('Failed to create template:', err)
    alert('Gagal membuat template baru. Pastikan API server berjalan.')
  }
}

const saveChanges = async () => {
  console.log('--- Start saveChanges ---')
  if (!draftTemplate.value || !draftTemplate.value.id) {
    console.warn('Abort save: draftTemplate or ID is missing', draftTemplate.value)
    showToast('Gagal: ID Template tidak ditemukan', 'error')
    return
  }

  isSaving.value = true
  saveStatus.value = 'Saving...'
  console.log('Sending request to API for template:', draftTemplate.value.id)

  try {
    const apiData = localToApi(draftTemplate.value)
    console.log('Converted data to API format:', apiData)

    const res = await fetch(`${API_BASE}/templates/${draftTemplate.value.id}`, {
      method: 'PUT',
      headers: { 
        'Content-Type': 'application/json',
        'ngrok-skip-browser-warning': 'true'
      },
      body: JSON.stringify(apiData)
    })

    console.log('API Response status:', res.status)

    if (!res.ok) {
       throw new Error(`HTTP error! status: ${res.status}`)
    }

    const updated = await res.json()
    console.log('API Data received:', updated)

    const localTpl = apiToLocal(updated)
    templates.value[activeIndex.value] = localTpl
    draftTemplate.value = { ...localTpl }
    
    saveStatus.value = '✅ Saved!'
    showToast('Template berhasil disimpan!', 'success')
    console.log('--- saveChanges Success ---')
    
    setTimeout(() => { saveStatus.value = '' }, 2000)
  } catch (err) {
    console.error('--- saveChanges ERROR ---', err)
    saveStatus.value = '❌ Failed'
    showToast(`Gagal menyimpan: ${err.message || 'API Error'}`, 'error')
    setTimeout(() => { saveStatus.value = '' }, 3000)
  } finally {
    isSaving.value = false
  }
}

const deleteTemplate = async (index) => {
  const tpl = templates.value[index]
  if (!confirm(`Hapus template "${tpl.name}"?`)) return

  try {
    await fetch(`${API_BASE}/templates/${tpl.id}`, { 
      method: 'DELETE',
      headers: { 'ngrok-skip-browser-warning': 'true' }
    })
    templates.value.splice(index, 1)
    if (activeIndex.value >= templates.value.length) {
      activeIndex.value = Math.max(0, templates.value.length - 1)
    }
    if (templates.value.length > 0) {
      draftTemplate.value = { ...templates.value[activeIndex.value] }
    }
  } catch (err) {
    console.error('Failed to delete template:', err)
  }
}

const setActive = async (index) => {
  const tpl = templates.value[index]
  try {
    await fetch(`${API_BASE}/templates/${tpl.id}/activate`, { 
      method: 'PATCH',
      headers: { 'ngrok-skip-browser-warning': 'true' }
    })
    templates.value.forEach((t, i) => { t.isActive = i === index })
  } catch (err) {
    console.error('Failed to activate template:', err)
  }
}

// --- History system (Undo/Redo) ---
const historyStack = ref([])
const historyIndex = ref(-1)
const isRestoring = ref(false)

const saveHistory = () => {
  if (isRestoring.value) return
  if (historyIndex.value < historyStack.value.length - 1) {
    historyStack.value.splice(historyIndex.value + 1)
  }
  historyStack.value.push(JSON.stringify(draftTemplate.value))
  historyIndex.value = historyStack.value.length - 1
}

const undo = () => {
  if (historyIndex.value > 0) {
    historyIndex.value--
    isRestoring.value = true
    draftTemplate.value = JSON.parse(historyStack.value[historyIndex.value])
    setTimeout(() => { isRestoring.value = false }, 50)
  }
}

const redo = () => {
  if (historyIndex.value < historyStack.value.length - 1) {
    historyIndex.value++
    isRestoring.value = true
    draftTemplate.value = JSON.parse(historyStack.value[historyIndex.value])
    setTimeout(() => { isRestoring.value = false }, 50)
  }
}

// Deep watch for changes with 300ms debounce
let historyTimeout
watch(draftTemplate, () => {
  if (isRestoring.value) return
  clearTimeout(historyTimeout)
  historyTimeout = setTimeout(() => {
    saveHistory()
  }, 300)
}, { deep: true })

onMounted(async () => {
  await fetchTemplates()
  saveHistory() // initial save
  
  window.addEventListener('keydown', (e) => {
    if (e.ctrlKey && e.key.toLowerCase() === 'z') {
      undo()
    } else if (e.ctrlKey && e.key.toLowerCase() === 'y') {
      redo()
    }
  })
})
// --------------------------------

// Emulate Flutter hex logic
const getRgba = (hex, alpha) => {
  if(!hex) return 'transparent'
  let c = hex.replace('#', '')
  if (c.length === 3) c = c.split('').map(x => x + x).join('')
  const r = parseInt(c.slice(0, 2), 16)
  const g = parseInt(c.slice(2, 4), 16)
  const b = parseInt(c.slice(4, 6), 16)
  return `rgba(${r}, ${g}, ${b}, ${alpha})`
}

// Drag functionality for custom text boxes
const activeDragIndex = ref(null)
const startPos = { x: 0, y: 0 }
const startElemPos = { x: 0, y: 0 }

const startDrag = (idx, event) => {
  activeDragIndex.value = idx
  startPos.x = event.clientX
  startPos.y = event.clientY
  
  // Get element size for center-snapping
  const el = event.currentTarget
  if (el) {
    const rect = el.getBoundingClientRect()
    startElemPos.width = rect.width
    startElemPos.height = rect.height
  } else {
    startElemPos.width = 0
    startElemPos.height = 0
  }
  
  if (idx === 'header') {
    if (!draftTemplate.value.headerPos) draftTemplate.value.headerPos = { x: 16, y: 16 }
    startElemPos.x = draftTemplate.value.headerPos.x
    startElemPos.y = draftTemplate.value.headerPos.y
  } else if (idx === 'body') {
    if (!draftTemplate.value.bodyPos) draftTemplate.value.bodyPos = { x: 16, y: 340 }
    startElemPos.x = draftTemplate.value.bodyPos.x
    startElemPos.y = draftTemplate.value.bodyPos.y
  } else {
    // Custom Text
    startElemPos.x = draftTemplate.value.customTexts[idx].x || 0
    startElemPos.y = draftTemplate.value.customTexts[idx].y || 0
  }
  
  event.preventDefault()
}

const onDrag = (event) => {
  if (activeRotateIndex.value !== null) {
    const angle = Math.atan2(event.clientY - startElemPos.cy, event.clientX - startElemPos.cx) * 180 / Math.PI
    let diff = angle - startElemPos.initialAngle
    let newRot = Math.round(startElemPos.initialRotation + diff)
    
    if (activeRotateIndex.value === 'header') {
      draftTemplate.value.headerPos.rotation = newRot
    } else if (activeRotateIndex.value === 'body') {
      draftTemplate.value.bodyPos.rotation = newRot
    } else {
      draftTemplate.value.customTexts[activeRotateIndex.value].rotation = newRot
    }
    return
  }

  if (activeDragIndex.value === null) return
  const dx = event.clientX - startPos.x
  const dy = event.clientY - startPos.y
  
  let newX = startElemPos.x + dx
  let newY = startElemPos.y + dy

  // Magnetic Snap to Center
  if (startElemPos.width) {
    const SNAP_THRESH = 15
    const centerX = 360 / 2 // 180
    const centerY = 480 / 2 // 240
    
    // Calculate current center of element
    const elemCenterX = newX + (startElemPos.width / 2)
    const elemCenterY = newY + (startElemPos.height / 2)
    
    // Snap X
    if (Math.abs(elemCenterX - centerX) < SNAP_THRESH) {
      newX = centerX - (startElemPos.width / 2)
    }
    // Snap Y
    if (Math.abs(elemCenterY - centerY) < SNAP_THRESH) {
      newY = centerY - (startElemPos.height / 2)
    }
  }

  if (activeDragIndex.value === 'header') {
    draftTemplate.value.headerPos.x = newX
    draftTemplate.value.headerPos.y = newY
  } else if (activeDragIndex.value === 'body') {
    draftTemplate.value.bodyPos.x = newX
    draftTemplate.value.bodyPos.y = newY
  } else {
    draftTemplate.value.customTexts[activeDragIndex.value].x = newX
    draftTemplate.value.customTexts[activeDragIndex.value].y = newY
  }
}

const stopDrag = () => {
  activeDragIndex.value = null
  activeRotateIndex.value = null
}

const resetLayout = () => {
  if (!confirm("Posisikan ulang elemen ke susunan asli?")) return
  
  isRestoring.value = true
  draftTemplate.value.headerPos = { x: 16, y: 16, rotation: 0 }
  draftTemplate.value.bodyPos = { x: 16, y: 340, rotation: 0 }
  
  if (draftTemplate.value.customTexts) {
    draftTemplate.value.customTexts.forEach((t, i) => {
      t.x = 40
      t.y = 80 + (i * 30)
      t.rotation = 0
    })
  }

  setTimeout(() => { 
    isRestoring.value = false
    saveHistory() 
  }, 50)
}


const activeRotateIndex = ref(null)

const startRotate = (idx, event) => {
  activeRotateIndex.value = idx
  
  // Calculate center of the rotating element
  const rect = event.target.parentElement.getBoundingClientRect()
  startElemPos.cx = rect.left + rect.width / 2
  startElemPos.cy = rect.top + rect.height / 2
  
  let currentRot = 0
  if (idx === 'header') {
    if (!draftTemplate.value.headerPos) draftTemplate.value.headerPos = { x: 16, y: 16, rotation: 0 }
    currentRot = draftTemplate.value.headerPos.rotation || 0
  } else if (idx === 'body') {
    if (!draftTemplate.value.bodyPos) draftTemplate.value.bodyPos = { x: 16, y: 340, rotation: 0 }
    currentRot = draftTemplate.value.bodyPos.rotation || 0
  } else {
    currentRot = draftTemplate.value.customTexts[idx].rotation || 0
  }
  
  startElemPos.initialAngle = Math.atan2(event.clientY - startElemPos.cy, event.clientX - startElemPos.cx) * 180 / Math.PI
  startElemPos.initialRotation = currentRot
  
  event.preventDefault()
}
</script>

<template>
  <div class="dashboard-layout">
    <aside class="sidebar glass-panel">
      <div class="brand">
        <div class="brand-logo">⏱</div>
        <h1>Chronos <span>Admin</span></h1>
      </div>

      <nav class="template-list">
        <div class="list-header">
          <span>Camera Templates</span>
          <div style="display: flex; gap: 8px;">
            <button @click="showToast('Notifikasi Percobaan!', 'success')" class="icon-btn" title="Test Toast">🔔</button>
            <button @click="addNewTemplate" class="icon-btn" title="Add New">+</button>
          </div>
        </div>

        <div v-if="isLoading" style="padding: 20px; text-align: center; color: var(--text-secondary);">
          Loading from API...
        </div>
        
        <div
          v-for="(tpl, idx) in templates" 
          :key="tpl.id"
          class="list-item"
          :class="{ active: activeIndex === idx }"
          @click="selectTemplate(idx)"
        >
          <span class="color-dot" :style="{ background: tpl.accentColor }"></span>
          <span class="list-item-name">
            {{ tpl.name }}
            <span v-if="tpl.isActive" class="active-badge">ACTIVE</span>
          </span>
          <div class="list-item-actions">
            <button v-if="!tpl.isActive" class="mini-btn activate" @click.stop="setActive(idx)" title="Set Active">⚡</button>
            <button class="mini-btn delete" @click.stop="deleteTemplate(idx)" title="Delete">🗑</button>
          </div>
        </div>
      </nav>
    </aside>

    <main class="main-content">
      <div class="workspace">
        <div class="editor-pane glass-panel">
          <TemplateEditor 
            v-model:template="draftTemplate" 
            :is-saving="isSaving"
            @save="saveChanges"
          />
        </div>

        <div class="preview-pane glass-panel">
          <div style="display: flex; justify-content: space-between; align-items: flex-start;">
            <div>
              <h3>Live Preview</h3>
              <p class="preview-sub">Representation of Flutter Camera UI</p>
            </div>
            <button class="reset-btn" @click="resetLayout">⟲ Reset Layout</button>
          </div>
          
          <div class="phone-mockup" @mousemove="onDrag" @mouseup="stopDrag" @mouseleave="stopDrag">
            
            <!-- Dummy Topbar -->
            <div class="app-topbar">
              <div class="topbar-left">
                <span class="topbar-icon">🗳️</span>
                <span class="topbar-title">Chronos</span>
              </div>
              <div class="topbar-right">
                <div class="topbar-avatar">👤</div>
              </div>
            </div>

            <!-- Camera Viewport 3:4 -->
            <div class="camera-viewport">
              
            <!-- Center Guidelines (Visible when dragging) -->
            <div class="guide-layer" :class="{ 'is-active': activeDragIndex !== null || activeRotateIndex !== null }">
              <div class="guide-line guide-v"></div>
              <div class="guide-line guide-h"></div>
            </div>
            
            <!-- Draggable Custom Text Boxes -->
            <div 
              v-for="(item, i) in draftTemplate.customTexts" 
              :key="item.id || i"
              class="draggable-text custom-text-box"
              :style="{ 
                left: (item.x || 0) + 'px', 
                top: (item.y || 0) + 'px', 
                color: item.color || '#FFFFFF', 
                fontSize: (item.fontSize || 14) + 'px',
                fontWeight: item.isBold ? '600' : '400',
                background: item.hasBackground ? getRgba(draftTemplate.boxColor, draftTemplate.boxOpacity) : 'transparent',
                padding: item.hasBackground ? '6px 12px' : '0',
                borderRadius: item.hasBackground ? '8px' : '0',
                boxShadow: item.hasBackground ? '0 4px 12px rgba(0,0,0,0.3)' : 'none',
                transform: `rotate(${item.rotation || 0}deg)`
              }"
              @mousedown="startDrag(i, $event)"
              :class="{ 'is-dragging': activeDragIndex === i || activeRotateIndex === i }"
            >
              {{ item.text }}
              <div class="rotator-handle" @mousedown.stop="startRotate(i, $event)">↻</div>
            </div>

            <!-- Simulated Camera Preview Watermark Components -->
            <div 
              v-if="draftTemplate.showLogo || draftTemplate.showTimestamp"
              class="wm-header draggable-text"
              :class="{ 'is-dragging': activeDragIndex === 'header' || activeRotateIndex === 'header' }"
              @mousedown="startDrag('header', $event)"
              :style="{ 
                backgroundColor: draftTemplate.textColor === '#000000' ? '#f1f5f9' : '#ffffff',
                left: (draftTemplate.headerPos?.x ?? 16) + 'px',
                top: (draftTemplate.headerPos?.y ?? 16) + 'px',
                transform: `rotate(${draftTemplate.headerPos?.rotation || 0}deg)`
              }"
            >
              <div v-if="draftTemplate.showLogo" class="wm-logo-placeholder" :style="{ backgroundColor: draftTemplate.logoUrl ? 'transparent' : draftTemplate.accentColor }">
                <img v-if="draftTemplate.logoUrl" :src="draftTemplate.logoUrl" style="width: 100%; height: 100%; object-fit: contain;" />
                <span v-else>🏢</span>
              </div>
              <div v-if="draftTemplate.showLogo && draftTemplate.showTimestamp" class="wm-divider"></div>
              <div v-if="draftTemplate.showTimestamp" class="wm-time" style="color: #000">14.30</div>
              
              <div class="rotator-handle" @mousedown.stop="startRotate('header', $event)">↻</div>
            </div>

            <!-- Dark Box / Metadata -->
            <div 
              class="wm-body draggable-text" 
              :class="{ 'is-dragging': activeDragIndex === 'body' || activeRotateIndex === 'body' }"
              @mousedown="startDrag('body', $event)"
              :style="{ 
                backgroundColor: getRgba(draftTemplate.boxColor, draftTemplate.boxOpacity),
                left: (draftTemplate.bodyPos?.x ?? 16) + 'px',
                top: (draftTemplate.bodyPos?.y ?? 340) + 'px',
                width: 'calc(100% - 32px)',
                transform: `rotate(${draftTemplate.bodyPos?.rotation || 0}deg)`
              }"
            >
              <div class="wm-accent-line" :style="{ backgroundColor: draftTemplate.accentColor }"></div>
              <div class="wm-details">
                <div v-if="draftTemplate.showTimestamp" class="wm-text wm-bold" :style="{ color: draftTemplate.textColor }">Selasa, 10/04/2026</div>
                <div v-if="draftTemplate.showAddress" class="wm-text" :style="{ color: draftTemplate.textColor }">Jl. Sudirman Kav 21, Jakarta Pusat, Indonesia</div>
                <div v-if="draftTemplate.showCoordinates" class="wm-text" :style="{ color: draftTemplate.textColor }">-6.21462, 106.84513</div>
                
                <div v-if="draftTemplate.showWeather" class="wm-text" :style="{ color: draftTemplate.textColor, display: 'flex', alignItems: 'center', gap: '4px' }">
                  <span style="font-size: 10px;">☁️</span> Temp: 28°C, Wind: 12 km/h
                </div>

                <div v-if="draftTemplate.showPIC && (!draftTemplate.dynamicFields || draftTemplate.dynamicFields.length === 0)" class="wm-pic" :style="{ color: draftTemplate.picColor }">
                  PIC : Guest User
                </div>

                <template v-if="draftTemplate.dynamicFields && draftTemplate.dynamicFields.length > 0">
                  <div v-for="fld in draftTemplate.dynamicFields" :key="fld.key" class="wm-pic" :style="{ color: draftTemplate.picColor, marginTop: '4px', display: 'flex', alignItems: 'center', gap: '6px' }">
                    <span>{{ fld.label }} :</span>
                    <input 
                      type="text" 
                      v-model="fld.mockValue" 
                      placeholder="Isi teks..." 
                      @mousedown.stop
                      :style="{ 
                        background: 'rgba(255, 255, 255, 0.1)', 
                        border: '1px solid rgba(255, 255, 255, 0.2)', 
                        color: 'inherit', 
                        fontSize: 'inherit', 
                        padding: '2px 6px', 
                        borderRadius: '4px', 
                        width: '120px', 
                        outline: 'none', 
                        fontFamily: 'inherit'
                      }" 
                    />
                  </div>
                </template>

                <div v-if="draftTemplate.showSignature" style="margin-top: 8px; border: 1px dashed rgba(255,255,255,0.3); height: 40px; border-radius: 4px; display: flex; align-items: center; justify-content: center;">
                  <span :style="{ color: draftTemplate.textColor, fontSize: '10px', opacity: 0.5 }">TTD Teknisi</span>
                </div>
              </div>
              <div v-if="draftTemplate.showMap" class="wm-map-placeholder" :style="{ borderColor: getRgba(draftTemplate.accentColor, 0.5) }">
                🗺 MAP
              </div>
              <div class="rotator-handle" @mousedown.stop="startRotate('body', $event)">↻</div>
            </div>
            </div>

            <!-- Dummy Bottom Nav -->
            <div class="app-bottombar">
              <div class="bottombar-icons">
                <span>⊞</span>
                <span>📍</span>
                <span>📁</span>
              </div>
              <div class="bottombar-fab"></div>
            </div>
          </div>
        </div>
      </div>
    </main>

    <Teleport to="body">
      <Transition name="toast">
        <div v-if="toast.show" class="toast-notification" :class="toast.type">
          <span class="toast-icon">{{ toast.type === 'success' ? '✅' : '❌' }}</span>
          <span class="toast-msg">{{ toast.message }}</span>
        </div>
      </Transition>
    </Teleport>
  </div>
</template>

<style scoped>
.dashboard-layout {
  display: grid;
  grid-template-columns: 260px 1fr;
  min-height: 100vh;
}

.glass-panel {
  background: var(--glass-bg);
  backdrop-filter: blur(20px);
  -webkit-backdrop-filter: blur(20px);
  border: 1px solid var(--glass-border);
  box-shadow: 0 8px 32px 0 rgba(0, 0, 0, 0.4);
}

.sidebar {
  border-right: 1px solid var(--glass-border);
  border-top: none;
  border-bottom: none;
  border-left: none;
  display: flex;
  flex-direction: column;
  height: 100vh;
  position: sticky;
  top: 0;
}

.brand {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 24px;
  border-bottom: 1px solid rgba(255, 255, 255, 0.05);
}

.brand-logo {
  width: 32px;
  height: 32px;
  background: var(--accent-color);
  border-radius: 8px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 1.2rem;
  box-shadow: 0 0 15px rgba(59, 130, 246, 0.4);
}

.brand h1 {
  font-size: 1.2rem;
  margin: 0;
  font-weight: 600;
}

.brand h1 span {
  color: var(--accent-color);
  font-weight: 400;
}

.template-list {
  padding: 20px 12px;
  display: flex;
  flex-direction: column;
  gap: 4px;
  overflow-y: auto;
  flex: 1;
}

.list-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 0 12px 12px 12px;
  font-size: 0.8rem;
  text-transform: uppercase;
  letter-spacing: 0.05em;
  color: var(--text-secondary);
}

.icon-btn {
  background: transparent;
  border: 1px solid var(--border-color);
  color: var(--text-secondary);
  width: 24px;
  height: 24px;
  border-radius: 6px;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s;
}

.icon-btn:hover {
  background: rgba(255, 255, 255, 0.1);
  color: white;
}

.list-item {
  background: transparent;
  border: none;
  color: var(--text-secondary);
  padding: 12px;
  border-radius: 8px;
  display: flex;
  align-items: center;
  gap: 12px;
  cursor: pointer;
  text-align: left;
  font-size: 0.95rem;
  transition: all 0.2s;
  width: 100%;
}

.list-item:hover {
  background: rgba(255, 255, 255, 0.05);
  color: var(--text-primary);
}

.list-item.active {
  background: rgba(59, 130, 246, 0.2);
  color: var(--accent-color);
  font-weight: 500;
  box-shadow: inset 0 0 12px rgba(59, 130, 246, 0.1);
  border: 1px solid rgba(59, 130, 246, 0.3);
}

.list-item-name {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 8px;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.active-badge {
  font-size: 0.55rem;
  background: rgba(16, 185, 129, 0.2);
  color: #10B981;
  padding: 2px 6px;
  border-radius: 4px;
  font-weight: 600;
  letter-spacing: 0.05em;
  white-space: nowrap;
}

.list-item-actions {
  display: flex;
  gap: 4px;
  opacity: 0;
  transition: opacity 0.2s;
}

.list-item:hover .list-item-actions {
  opacity: 1;
}

.mini-btn {
  background: transparent;
  border: none;
  cursor: pointer;
  font-size: 0.7rem;
  padding: 2px 4px;
  border-radius: 4px;
  transition: all 0.2s;
}

.mini-btn.activate:hover {
  background: rgba(59, 130, 246, 0.2);
}

.mini-btn.delete:hover {
  background: rgba(239, 68, 68, 0.2);
}

.color-dot {
  width: 10px;
  height: 10px;
  border-radius: 50%;
  box-shadow: 0 0 5px rgba(0,0,0,0.5);
  flex-shrink: 0;
}

.main-content {
  padding: 32px;
  height: 100vh;
  overflow: hidden;
}

.workspace {
  display: grid;
  grid-template-columns: 430px 1fr;
  gap: 32px;
  max-width: 1600px;
  margin: 0 auto;
  height: 100%;
}

.editor-pane {
  padding: 32px;
  border-radius: 16px;
  height: 100%;
  overflow-y: auto;
  scrollbar-width: thin;
  scrollbar-color: var(--accent-color) transparent;
}

.preview-pane {
  padding: 32px;
  border-radius: 16px;
  display: flex;
  flex-direction: column;
  align-items: center;
  height: 100%;
  overflow-y: auto;
  scrollbar-width: thin;
}

.preview-pane h3 {
  margin: 0;
  font-size: 1.25rem;
  font-weight: 500;
}

.preview-sub {
  color: var(--text-secondary);
  font-size: 0.85rem;
  margin-top: 4px;
  margin-bottom: 24px;
}

.reset-btn {
  background: transparent;
  color: var(--text-secondary);
  border: 1px solid var(--border-color);
  padding: 6px 12px;
  border-radius: 6px;
  font-size: 0.8rem;
  font-weight: 500;
  cursor: pointer;
  transition: all 0.2s;
  display: flex;
  align-items: center;
  gap: 6px;
}

.reset-btn:hover {
  background: rgba(255, 255, 255, 0.05);
  color: white;
}

.phone-mockup {
  width: 400px;
  height: 750px;
  background: #121214;
  border-radius: 36px;
  border: 8px solid #111;
  position: relative;
  overflow: hidden;
  margin: 0 auto;
  box-shadow: 0 20px 50px rgba(0,0,0,0.5);
  display: flex;
  flex-direction: column;
}

.app-topbar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 20px;
  background: #121214;
  z-index: 2;
}

.topbar-left {
  display: flex;
  align-items: center;
  gap: 12px;
}

.topbar-icon {
  font-size: 24px;
}

.topbar-title {
  color: #FFFFFF;
  font-size: 20px;
  font-weight: 500;
}

.topbar-avatar {
  background: #EAB308; /* Yellow */
  width: 32px;
  height: 32px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 16px;
  color: #333;
}

.camera-viewport {
  position: relative;
  width: 360px; /* Adjusting for padding */
  height: 480px; /* 3:4 Aspect Ratio based on width 360 (360 * 4/3 = 480) */
  margin: 16px auto;
  border-radius: 20px;
  background: #1E1E20; /* Dark gray */
  background-image: radial-gradient(circle at 50% 50%, #2A2A2D 0%, #171719 100%);
  overflow: hidden;
  box-shadow: 0 4px 20px rgba(0,0,0,0.5);
  border: 1px solid rgba(255, 255, 255, 0.05);
}

.app-bottombar {
  margin-top: auto;
  background: #1E1E20; /* Dark gray matching app */
  height: 60px;
  border-top-left-radius: 20px;
  border-top-right-radius: 20px;
  position: relative;
  display: flex;
  align-items: center;
  padding: 0 40px;
  border-top: 1px solid rgba(255, 255, 255, 0.05); /* Subtle separator */
}

.bottombar-icons {
  display: flex;
  gap: 30px;
  color: white;
  font-size: 20px;
  opacity: 0.9;
}

.bottombar-fab {
  position: absolute;
  right: 30px;
  top: -24px;
  width: 56px;
  height: 56px;
  background: #EAB308; /* Yellow */
  border-radius: 50%;
  border: 4px solid #121214; /* Match phone mockup bg */
  box-shadow: 0 2px 8px rgba(0,0,0,0.2);
}

/* Legacy layout was: .watermark-overlay */

.wm-header {
  display: inline-flex;
  align-items: center;
  padding: 6px 10px;
  border-radius: 6px;
  align-self: flex-start;
  box-shadow: 0 2px 8px rgba(0,0,0,0.2);
}

.wm-logo-placeholder {
  width: 34px;
  height: 34px;
  border-radius: 4px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 18px;
}

.wm-divider {
  width: 1px;
  height: 24px;
  background: rgba(0,0,0,0.2);
  margin: 0 10px;
}

.wm-time {
  font-size: 26px;
  font-weight: 600;
  letter-spacing: -1px;
}

.wm-body {
  display: flex;
  padding: 10px;
  border-radius: 8px;
  box-shadow: 0 4px 12px rgba(0,0,0,0.3);
  box-sizing: border-box;
}

.wm-accent-line {
  width: 3px;
  border-radius: 2px;
  margin-right: 10px;
  flex-shrink: 0;
}

.wm-details {
  display: flex;
  flex-direction: column;
  gap: 4px;
  flex: 1;
}

/* Guidelines */
.guide-layer {
  position: absolute;
  top: 0; left: 0; right: 0; bottom: 0;
  pointer-events: none;
  opacity: 0;
  transition: opacity 0.2s ease;
  z-index: 10;
}

.guide-layer.is-active {
  opacity: 1;
}

.guide-line {
  position: absolute;
  background-color: rgba(59, 130, 246, 0.5); /* Accent color with opacity */
}

.guide-v {
  top: 0; bottom: 0;
  left: 50%;
  width: 1px;
  transform: translateX(-50%);
  background-image: linear-gradient(to bottom, transparent 50%, rgba(59, 130, 246, 0.8) 50%);
  background-size: 1px 10px;
  background-color: transparent;
}

.guide-h {
  left: 0; right: 0;
  top: 50%;
  height: 1px;
  transform: translateY(-50%);
  background-image: linear-gradient(to right, transparent 50%, rgba(59, 130, 246, 0.8) 50%);
  background-size: 10px 1px;
  background-color: transparent;
}

.wm-text {
  font-size: 10px;
  line-height: 1.3;
}

.wm-bold {
  font-weight: 500;
}

.wm-pic {
  font-size: 12px;
  font-weight: 500;
  margin-top: 4px;
}

.wm-map-placeholder {
  width: 70px;
  height: 70px;
  border-radius: 6px;
  border: 2px solid;
  margin-left: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 10px;
  background: rgba(0,0,0,0.5);
  color: white;
  flex-shrink: 0;
}

.draggable-text {
  position: absolute;
  cursor: grab;
  user-select: none;
  border: 1px dashed transparent;
  transition: border 0.2s, box-shadow 0.2s;
  z-index: 50;
}

.custom-text-box {
  white-space: nowrap;
}

.draggable-text:hover {
  border-color: rgba(255, 255, 255, 0.5);
}

.draggable-text.is-dragging {
  cursor: grabbing;
  border-color: var(--accent-color);
  box-shadow: 0 0 15px rgba(59, 130, 246, 0.4);
}

.rotator-handle {
  position: absolute;
  top: -24px;
  left: 50%;
  margin-left: -12px;
  width: 24px;
  height: 24px;
  background: white;
  border-radius: 50%;
  box-shadow: 0 0 5px rgba(0,0,0,0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: grab;
  color: black;
  font-size: 14px;
  opacity: 0;
  transition: opacity 0.2s;
  z-index: 100;
}

.draggable-text:hover .rotator-handle,
.draggable-text.is-dragging .rotator-handle {
  opacity: 1;
}

.rotator-handle:active {
  cursor: grabbing;
}

.toast-notification {
  position: fixed;
  bottom: 24px;
  right: 24px;
  padding: 12px 20px;
  border-radius: 12px;
  background: #1f2937; /* Solid dark background */
  backdrop-filter: blur(20px);
  border: 1px solid rgba(255, 255, 255, 0.2);
  box-shadow: 0 10px 30px rgba(0,0,0,0.6);
  display: flex;
  align-items: center;
  gap: 12px;
  z-index: 9999;
  min-width: 250px;
}

.toast-notification.success {
  border-left: 4px solid #10B981;
}

.toast-notification.error {
  border-left: 4px solid #EF4444;
}

.toast-icon {
  font-size: 20px;
}

.toast-msg {
  color: white;
  font-size: 0.95rem;
  font-weight: 500;
}

/* Toast Animation */
.toast-enter-active,
.toast-leave-active {
  transition: all 0.4s cubic-bezier(0.175, 0.885, 0.32, 1.275);
}

.toast-enter-from {
  opacity: 0;
  transform: translateY(20px) scale(0.9);
}

.toast-leave-to {
  opacity: 0;
  transform: translateX(20px);
}
</style>
