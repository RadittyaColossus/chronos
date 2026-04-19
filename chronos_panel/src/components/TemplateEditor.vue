<script setup>
import { ref } from 'vue'
import { removeBackground } from '@imgly/background-removal'

const template = defineModel('template', {
  type: Object,
  required: true
})

const emit = defineEmits(['save'])

const isProcessingLogo = ref(false)
const aiProgress = ref(0)
const aiStatus = ref('')

const props = defineProps({
  isSaving: {
    type: Boolean,
    default: false
  }
})

// Convert uploaded image to WEBP and remove background
const handleLogoUpload = async (event) => {
  const file = event.target.files[0]
  if (!file) return

  isProcessingLogo.value = true
  aiProgress.value = 0
  aiStatus.value = 'Preparing'

  try {
    const objectURL = URL.createObjectURL(file)
    
    // Automatically remove background using local AI model & output as WEBP!
    const blob = await removeBackground(objectURL, {
      output: { format: 'image/webp', quality: 0.8 },
      progress: (key, current, total) => {
        if (key.includes('fetch')) {
          aiStatus.value = 'Downloading AI'
        } else {
          aiStatus.value = 'Processing'
        }
        if (total) {
          aiProgress.value = Math.round((current / total) * 100)
        }
      }
    })
    
    const reader = new FileReader()
    reader.onload = (e) => {
      template.value.logoUrl = e.target.result
      isProcessingLogo.value = false
    }
    reader.readAsDataURL(blob)

  } catch (error) {
    console.error("Failed to remove background:", error)
    alert("Gagal menghapus background otomatis. Mungkin gambar terlalu rumit.")
    isProcessingLogo.value = false
  }
}

const addCustomText = () => {
  if (!template.value.customTexts) {
    template.value.customTexts = []
  }
  template.value.customTexts.push({
    id: Date.now(),
    text: 'Teks Baru',
    x: 40,
    y: 80,
    color: '#FFFFFF',
    fontSize: 16,
    hasBackground: true
  })
}

const removeCustomText = (index) => {
  template.value.customTexts.splice(index, 1)
}

const addDynamicField = () => {
  if (!template.value.dynamicFields) {
    template.value.dynamicFields = []
  }
  template.value.dynamicFields.push({
    key: `field_${Date.now()}`,
    label: 'Label Baru',
    icon: 'assignment'
  })
}

const removeDynamicField = (index) => {
  template.value.dynamicFields.splice(index, 1)
}
</script>

<template>
  <div class="editor-container">
    <div class="header">
      <h2>Template Configuration</h2>
      <button 
        class="save-btn" 
        @click="emit('save')" 
        :disabled="props.isSaving"
      >
        <template v-if="props.isSaving">
          <span class="spinner-small"></span>
          Saving...
        </template>
        <template v-else>
          Save to Database
        </template>
      </button>
    </div>

    <div class="config-section">
      <h3>Design Properties</h3>
      
      <div class="control-group">
        <label>Template Name</label>
        <input type="text" v-model="template.name" class="glass-input" />
      </div>

      <div class="row">
        <div class="control-group">
          <label>Box Background color</label>
          <div class="color-picker-wrap">
            <input type="color" v-model="template.boxColor" />
            <input type="text" v-model="template.boxColor" class="glass-input" />
          </div>
        </div>

        <div class="control-group">
          <label>Accent Color</label>
          <div class="color-picker-wrap">
            <input type="color" v-model="template.accentColor" />
            <input type="text" v-model="template.accentColor" class="glass-input" />
          </div>
        </div>
      </div>

      <div class="row">
        <div class="control-group">
          <label>Text Color</label>
          <div class="color-picker-wrap">
            <input type="color" v-model="template.textColor" />
            <input type="text" v-model="template.textColor" class="glass-input" />
          </div>
        </div>

        <div class="control-group">
          <label>PIC Text Color</label>
          <div class="color-picker-wrap">
            <input type="color" v-model="template.picColor" />
            <input type="text" v-model="template.picColor" class="glass-input" />
          </div>
        </div>
      </div>
      
      <div class="row">
        <div class="control-group">
          <label>Box Opacity: {{ template.boxOpacity }}</label>
          <input type="range" v-model.number="template.boxOpacity" min="0" max="1" step="0.05" class="glass-slider" />
        </div>
      </div>
    </div>

    <div class="config-section">
      <h3>Custom Assets</h3>
      <div class="toggles-grid">
        <div class="toggle-card" style="grid-column: span 2;">
          <span class="toggle-info">
            <strong>Custom Logo (WEBP)</strong>
            <span>Upload any image • AI Background Removal</span>
          </span>
          <label class="upload-btn" :class="{ disabled: isProcessingLogo }">
            {{ isProcessingLogo ? `${aiStatus}: ${aiProgress}%` : 'Upload Logo' }}
            <input type="file" accept="image/*" @change="handleLogoUpload" hidden :disabled="isProcessingLogo" />
          </label>
        </div>
      </div>
    </div>

    <div class="config-section">
      <h3>Custom Extra Texts</h3>
      <div class="toggles-grid">
        <div class="toggle-card" style="grid-column: span 2; flex-direction: column; align-items: stretch; gap: 16px;">
          <div class="section-header">
            <span class="toggle-info">
              <strong>Additional Labels</strong>
              <span>Custom text lines at the bottom</span>
            </span>
            <button class="add-text-btn" @click="addCustomText">Add Text</button>
          </div>
          
          <div v-if="template.customTexts && template.customTexts.length > 0" class="custom-texts-list">
            <div v-for="(txt, idx) in template.customTexts" :key="txt.id || idx" class="text-input-row" style="flex-direction: column; align-items: stretch;">
              <div style="display: flex; gap: 8px;">
                <input type="text" v-model="txt.text" class="glass-input" placeholder="Isi text..." />
                <input type="color" v-model="txt.color" style="height: 38px; width: 38px; flex-shrink: 0; cursor: pointer; background: transparent; border: 1px solid var(--border-color); border-radius: 6px; padding: 0;" />
                <button class="remove-btn" @click="removeCustomText(idx)">&times;</button>
              </div>
              <small style="color: var(--text-secondary); font-size: 0.7rem; align-self: flex-start;">
                Posisi: (X: {{ Math.round(txt.x || 0) }}, Y: {{ Math.round(txt.y || 0) }}) - <i style="color: var(--accent-color);">Tahan & Geser teks di layar Preview 👉</i>
              </small>
            </div>
          </div>
          <div v-else class="empty-state">
            <span class="preview-sub" style="margin: 0; display: block; text-align: center; opacity: 0.5;">Belum ada text tambahan</span>
          </div>
        </div>
      </div>
    </div>

    <div class="config-section">
      <h3>Dynamic Input Fields</h3>
      <div class="toggles-grid">
        <div class="toggle-card" style="grid-column: span 2; flex-direction: column; align-items: stretch; gap: 16px;">
          <div class="section-header">
            <span class="toggle-info">
              <strong>Custom Form Fields</strong>
              <span>Fields teknisi harus isi (Nama Proyek, dll)</span>
            </span>
            <button class="add-text-btn" @click="addDynamicField">Add Field</button>
          </div>
          
          <div v-if="template.dynamicFields && template.dynamicFields.length > 0" class="custom-texts-list">
            <div v-for="(fld, idx) in template.dynamicFields" :key="fld.key" class="text-input-row" style="flex-direction: column; align-items: stretch;">
              <div style="display: flex; gap: 8px;">
                <input type="text" v-model="fld.label" class="glass-input" placeholder="Nama Label..." />
                <input type="text" v-model="fld.icon" class="glass-input" style="width: 100px;" placeholder="Icon info..." title="Material Icon Name" />
                <button class="remove-btn" @click="removeDynamicField(idx)">&times;</button>
              </div>
            </div>
          </div>
          <div v-else class="empty-state">
            <span class="preview-sub" style="margin: 0; display: block; text-align: center; opacity: 0.5;">Hanya field PIC (Default)</span>
          </div>
        </div>
      </div>
    </div>

    <div class="config-section">
      <h3>Modules Visibility (On/Off)</h3>
      
      <div class="toggles-grid">
        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show Logo</strong>
            <span>Company mark</span>
          </span>
          <input type="checkbox" v-model="template.showLogo" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show Timestamp</strong>
            <span>Current Date & Time</span>
          </span>
          <input type="checkbox" v-model="template.showTimestamp" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show Address</strong>
            <span>Geocoded Place</span>
          </span>
          <input type="checkbox" v-model="template.showAddress" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show Map</strong>
            <span>OSM Mini Map</span>
          </span>
          <input type="checkbox" v-model="template.showMap" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>
        
        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show PIC</strong>
            <span>Person in charge</span>
          </span>
          <input type="checkbox" v-model="template.showPIC" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Show Weather</strong>
            <span>Cuaca Suhu (Cloudy, 28°C)</span>
          </span>
          <input type="checkbox" v-model="template.showWeather" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card" style="border-color: rgba(239, 68, 68, 0.5);">
          <span class="toggle-info">
            <strong>Video Watermark</strong>
            <span>Merender watermark pada video (.srt/overlay)</span>
          </span>
          <input type="checkbox" v-model="template.showVideoWatermark" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>

        <label class="toggle-card">
          <span class="toggle-info">
            <strong>Digital Signature</strong>
            <span>Tanda Tangan Teknisi</span>
          </span>
          <input type="checkbox" v-model="template.showSignature" class="toggle-check" />
          <span class="toggle-ui"></span>
        </label>
      </div>
    </div>
  </div>
</template>

<style scoped>
.editor-container {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  border-bottom: 1px solid var(--glass-border);
  padding-bottom: 16px;
}

.header h2 {
  margin: 0;
  font-size: 1.25rem;
  font-weight: 500;
  letter-spacing: -0.02em;
}

.save-btn {
  background: var(--accent-color);
  color: white;
  border: none;
  padding: 8px 16px;
  border-radius: 8px;
  font-weight: 500;
  cursor: pointer;
  transition: all 0.2s ease;
  box-shadow: 0 4px 12px rgba(59, 130, 246, 0.2);
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  min-width: 140px;
}

.save-btn:disabled {
  opacity: 0.7;
  cursor: not-allowed;
  transform: none;
}

.save-btn:hover {
  background: var(--accent-hover);
  transform: translateY(-1px);
}

.config-section {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.config-section h3 {
  font-size: 0.85rem;
  text-transform: uppercase;
  letter-spacing: 0.05em;
  color: var(--text-secondary);
  margin: 0;
}

.section-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.add-text-btn {
  background: transparent;
  color: var(--accent-color);
  border: 1px solid var(--accent-color);
  padding: 4px 12px;
  border-radius: 4px;
  font-size: 0.75rem;
  font-weight: 500;
  cursor: pointer;
  transition: all 0.2s;
}

.add-text-btn:hover {
  background: var(--accent-color);
  color: white;
}

.custom-texts-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.text-input-row {
  display: flex;
  gap: 8px;
  align-items: center;
}

.remove-btn {
  background: rgba(239, 68, 68, 0.1);
  color: #ef4444;
  border: 1px solid rgba(239, 68, 68, 0.3);
  font-size: 1.2rem;
  width: 38px;
  height: 38px;
  border-radius: 6px;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s;
  flex-shrink: 0;
}

.remove-btn:hover {
  background: #ef4444;
  color: white;
}

.empty-state {
  font-size: 0.85rem;
  font-style: italic;
  padding: 8px 0;
}

.row {
  display: flex;
  gap: 16px;
}

.control-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
  flex: 1;
}

.control-group label {
  font-size: 0.9rem;
  color: var(--text-primary);
}

.glass-input {
  background: rgba(0, 0, 0, 0.4);
  border: 1px solid var(--glass-border);
  border-radius: 8px;
  padding: 10px 12px;
  color: white;
  font-family: inherit;
  font-size: 0.9rem;
  transition: all 0.2s;
  width: 100%;
}

.glass-input:focus {
  outline: none;
  border-color: var(--accent-color);
  background: rgba(0, 0, 0, 0.6);
  box-shadow: 0 0 15px rgba(59, 130, 246, 0.2);
}

.color-picker-wrap {
  display: flex;
  gap: 8px;
}

.color-picker-wrap input[type="color"] {
  height: 40px;
  width: 40px;
  padding: 0;
  border: 1px solid var(--border-color);
  border-radius: 6px;
  background: transparent;
  cursor: pointer;
  flex-shrink: 0;
}

input[type="range"].glass-slider {
  -webkit-appearance: none;
  width: 100%;
  background: transparent;
}
input[type="range"].glass-slider::-webkit-slider-thumb {
  -webkit-appearance: none;
  height: 16px;
  width: 16px;
  border-radius: 50%;
  background: var(--accent-color);
  cursor: pointer;
  margin-top: -6px;
  box-shadow: 0 0 10px rgba(59, 130, 246, 0.5);
}
input[type="range"].glass-slider::-webkit-slider-runnable-track {
  width: 100%;
  height: 4px;
  cursor: pointer;
  background: rgba(255,255,255,0.1);
  border-radius: 2px;
}

.toggles-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}

.toggle-card {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 12px 16px;
  background: rgba(255, 255, 255, 0.04);
  border: 1px solid var(--glass-border);
  border-radius: 12px;
  cursor: pointer;
  transition: all 0.2s;
}

.toggle-card:hover {
  background: rgba(255, 255, 255, 0.08);
  border-color: rgba(255, 255, 255, 0.2);
}

.toggle-info {
  display: flex;
  flex-direction: column;
}

.toggle-info strong {
  font-size: 0.9rem;
  font-weight: 500;
}

.toggle-info span {
  font-size: 0.75rem;
  color: var(--text-secondary);
}

.toggle-check {
  display: none;
}

.toggle-ui {
  position: relative;
  width: 36px;
  height: 20px;
  background: rgba(0, 0, 0, 0.3);
  border-radius: 10px;
  border: 1px solid var(--border-color);
  transition: all 0.3s ease;
}

.toggle-ui::after {
  content: '';
  position: absolute;
  top: 2px;
  left: 2px;
  width: 14px;
  height: 14px;
  background: var(--text-secondary);
  border-radius: 50%;
  transition: all 0.3s cubic-bezier(0.4, 0.0, 0.2, 1);
}

.toggle-check:checked + .toggle-ui {
  background: var(--accent-color);
  border-color: var(--accent-color);
}

.upload-btn {
  background: var(--border-color);
  color: white;
  padding: 4px 12px;
  border-radius: 4px;
  font-size: 0.8rem;
  font-weight: 500;
  cursor: pointer;
  transition: all 0.2s;
  text-align: center;
}

.upload-btn:hover:not(.disabled) {
  background: var(--accent-color);
}

.upload-btn.disabled {
  opacity: 0.5;
  cursor: not-allowed;
  animation: pulse 1.5s infinite;
}

@keyframes pulse {
  0% { opacity: 0.5; }
  50% { opacity: 0.8; background: var(--accent-color); }
  100% { opacity: 0.5; }
}

.spinner-small {
  width: 16px;
  height: 16px;
  border: 2px solid rgba(255, 255, 255, 0.3);
  border-top-color: #fff;
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to { transform: rotate(360deg); }
}
</style>
