<template>
  <Dialog :dialog-id="DialogID.ProductImport">
    <DialogContent :class="'max-h-[90vh] w-full overflow-y-auto md:max-w-xl lg:max-w-4xl'">
      <DialogHeader>
        <DialogTitle>{{ $t("components.item.product_import.title") }}</DialogTitle>
      </DialogHeader>

      <div
        v-if="errorMessage"
        class="flex items-center gap-2 rounded-md border border-destructive bg-destructive/10 p-4 text-destructive"
        role="alert"
      >
        <MdiAlertCircleOutline class="text-destructive" />
        <span class="text-sm font-medium">{{ errorMessage }}</span>
      </div>

      <!-- The input is never disabled so a keyboard-wedge scanner can fire barcodes back to back
           while earlier lookups are still in flight. -->
      <div ref="barcodeInputWrapper" class="flex items-center gap-3">
        <FormTextField
          v-model="barcode"
          class="grow"
          :label="$t('components.item.product_import.barcode')"
          :placeholder="$t('components.item.product_import.scan_placeholder')"
          autocomplete="off"
          @keydown.enter.prevent="submitBarcode"
        />
        <Button class="mt-auto h-10" @click="submitBarcode">
          <MdiBarcode class="size-5" />
          {{ $t("components.item.product_import.search_item") }}
        </Button>
        <Button
          variant="outline"
          class="mt-auto h-10"
          :title="$t('components.item.product_import.scan_with_camera')"
          @click="openScanner"
        >
          <MdiBarcodeScan class="size-5" />
        </Button>
        <Button
          v-if="speechSupported"
          variant="outline"
          class="mt-auto h-10"
          :title="
            speakResults
              ? $t('components.item.product_import.speech_disable')
              : $t('components.item.product_import.speech_enable')
          "
          :aria-pressed="speakResults"
          @click="toggleSpeech"
        >
          <MdiVolumeHigh v-if="speakResults" class="size-5" />
          <MdiVolumeOff v-else class="size-5" />
        </Button>
      </div>

      <Separator />

      <BaseCard>
        <Table class="w-full whitespace-nowrap">
          <TableHeader>
            <TableRow>
              <TableHead
                v-for="h in headers"
                :key="h.value"
                class="text-no-transform bg-secondary text-sm text-secondary-foreground hover:bg-secondary/90"
              >
                <div
                  class="flex items-center gap-1"
                  :class="{
                    'justify-center': h.align === 'center',
                  }"
                >
                  <template v-if="typeof h === 'string'">{{ h }}</template>
                  <template v-else>{{ $t(h.text) }}</template>
                </div>
              </TableHead>
            </TableRow>
          </TableHeader>

          <TableBody>
            <template v-for="entry in entries" :key="entry.id">
              <!-- One header row per scanned barcode -->
              <TableRow class="bg-muted/50 hover:bg-muted/50">
                <TableCell :colspan="headers.length">
                  <div class="flex items-center gap-3">
                    <MdiBarcode class="size-4 shrink-0" />
                    <span class="font-mono text-sm">{{ entry.barcode }}</span>
                    <MdiLoading v-if="entry.status === 'searching'" class="size-4 animate-spin" />
                    <span v-else-if="entry.status === 'not_found'" class="text-sm text-muted-foreground">
                      {{ $t("components.item.product_import.error_not_found") }}
                    </span>
                    <span v-else-if="entry.status === 'error'" class="text-sm text-destructive">
                      {{ entry.error }}
                    </span>
                    <span v-else-if="entry.selected === -1" class="text-sm text-muted-foreground">
                      {{ $t("components.item.product_import.skipped") }}
                    </span>
                    <span class="grow" />
                    <Button v-if="entry.status === 'error'" variant="ghost" size="sm" @click="lookup(entry)">
                      {{ $t("components.item.product_import.retry") }}
                    </Button>
                    <label class="flex items-center gap-2 text-sm">
                      {{ $t("global.quantity") }}
                      <Input v-model.number="entry.quantity" type="number" min="1" class="h-8 w-20" />
                    </label>
                    <Button
                      variant="ghost"
                      size="icon"
                      class="size-8"
                      :title="$t('components.item.product_import.remove')"
                      @click="removeEntry(entry.id)"
                    >
                      <MdiClose class="size-4" />
                    </Button>
                  </div>
                </TableCell>
              </TableRow>

              <TableRow
                v-for="(p, index) in entry.products"
                :key="`${entry.id}-${index}`"
                class="cursor-pointer"
                :class="{ selected: entry.selected === index }"
                @click="selectProduct(entry, index)"
              >
                <TableCell
                  v-for="h in headers"
                  :key="h.value"
                  :class="{
                    'text-center': h.align === 'center',
                  }"
                >
                  <template v-if="h.type === 'name'">
                    <div class="flex items-center space-x-4">
                      <img
                        v-if="p.imageBase64"
                        :src="p.imageBase64"
                        class="w-16 rounded object-fill shadow-sm"
                        alt="Product's photo"
                      />
                      <span class="whitespace-normal text-sm font-medium">
                        {{ p.item.name }}
                      </span>
                    </div>
                  </template>
                  <template v-else-if="h.type === 'url'">
                    <NuxtLink class="underline" :to="'https://' + extractValue(p, h.value)" target="_blank">{{
                      extractValue(p, h.value)
                    }}</NuxtLink>
                  </template>

                  <slot v-else :name="cell(h)">
                    {{ extractValue(p, h.value) }}
                  </slot>
                </TableCell>
              </TableRow>
            </template>

            <TableRow v-if="entries.length === 0" class="hover:bg-transparent">
              <TableCell :colspan="headers.length" class="py-6 text-center text-sm text-muted-foreground">
                {{ $t("components.item.product_import.empty") }}
              </TableCell>
            </TableRow>
          </TableBody>
        </Table>
      </BaseCard>

      <!-- Import destination. A single import hands location and tags on to the create dialog;
           the entity type only applies to bulk imports, since the create dialog picks its own. -->
      <div v-if="entries.length > 0" class="grid gap-3 md:grid-cols-2">
        <LocationSelector v-model="location" />
        <div v-if="selectedEntries.length > 1" class="flex flex-col gap-1">
          <Label class="px-1">{{ $t("global.entity_type") }}</Label>
          <EntitySelector
            :selected-entity-type="entityTypeId ?? undefined"
            :entity-types="itemTypes"
            @entity-type-changed="(id: string) => (entityTypeId = id)"
          />
        </div>
        <TagSelector v-model="tagIds" :tags="tags ?? []" class="md:col-span-2" />
      </div>

      <DialogFooter class="gap-2">
        <Button v-if="entries.length > 0" type="button" variant="outline" :disabled="importing" @click="clearEntries">
          {{ $t("components.item.product_import.clear") }}
        </Button>
        <Button type="button" :disabled="selectedEntries.length === 0 || importing || pending" @click="importSelected">
          <MdiLoading v-if="importing" class="animate-spin" />
          {{
            selectedEntries.length > 1
              ? $t("components.item.product_import.import_count", { count: selectedEntries.length })
              : $t("components.item.product_import.import_selected")
          }}
        </Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>

<script setup lang="ts">
  import { useI18n } from "vue-i18n";
  import { DialogID } from "@/components/ui/dialog-provider/utils";
  import { Button } from "~/components/ui/button";
  import { Input } from "~/components/ui/input";
  import { Label } from "~/components/ui/label";
  import { toast } from "@/components/ui/sonner";
  import type { BarcodeProduct, EntitySummary } from "~~/lib/api/types/data-contracts";
  import { AttachmentTypes } from "~~/lib/api/types/non-generated";
  import { useDialog } from "~/components/ui/dialog-provider";
  import MdiAlertCircleOutline from "~icons/mdi/alert-circle-outline";
  import MdiBarcode from "~icons/mdi/barcode";
  import MdiBarcodeScan from "~icons/mdi/barcode-scan";
  import MdiClose from "~icons/mdi/close";
  import MdiLoading from "~icons/mdi/loading";
  import MdiVolumeHigh from "~icons/mdi/volume-high";
  import MdiVolumeOff from "~icons/mdi/volume-off";
  import { useLocalStorage } from "@vueuse/core";
  import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
  import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from "@/components/ui/table";
  import { Separator } from "@/components/ui/separator";
  import BaseCard from "@/components/Base/Card.vue";
  import FormTextField from "@/components/Form/TextField.vue";
  import LocationSelector from "~/components/Location/Selector.vue";
  import TagSelector from "~/components/Tag/Selector.vue";
  import EntitySelector from "~/components/Entity/Selector.vue";
  import { dataURLtoFile } from "~/components/Form/photo-uploader";
  import { useLocationStore } from "~~/stores/locations";
  import { useTagStore } from "~/stores/tags";
  import { useEntityTypeStore } from "~~/stores/entityTypes";

  const { openDialog, closeDialog, registerOpenDialogCallback } = useDialog();
  const { t, locale } = useI18n();

  type ScanEntry = {
    id: number;
    barcode: string;
    quantity: number;
    status: "searching" | "found" | "not_found" | "error";
    error?: string;
    products: BarcodeProduct[];
    // Index into products, or -1 to skip this barcode on import
    selected: number;
  };

  const barcode = ref<string>("");
  const barcodeInputWrapper = ref<HTMLElement | null>(null);
  const entries = ref<ScanEntry[]>([]);
  const errorMessage = ref<string | null>(null);
  const importing = ref(false);

  // Read each lookup result aloud so a scan session doesn't need eyes on the screen.
  // Per-browser preference, on by default.
  const speechSupported = import.meta.client && "speechSynthesis" in window;
  const speakResults = useLocalStorage("homebox/preferences/barcode-speech", true);
  // Long product titles are cut down so back-to-back scans don't queue up minutes of speech
  const SPOKEN_NAME_MAX_WORDS = 8;

  function speak(text: string) {
    if (!speechSupported || !speakResults.value) {
      return;
    }
    const utterance = new SpeechSynthesisUtterance(text);
    utterance.lang = locale.value;
    window.speechSynthesis.speak(utterance);
  }

  let audioContext: AudioContext | null = null;
  const ERROR_TONE_MS = 350;

  // Two short low beeps, so a failure is distinguishable from a product name without listening closely
  function playErrorTone() {
    if (!import.meta.client || !("AudioContext" in window)) {
      return;
    }
    audioContext ??= new AudioContext();
    // Browsers start the context suspended until a user gesture; scanning (Enter/click) counts as one
    audioContext.resume();

    const start = audioContext.currentTime;
    for (const offset of [0, 0.2]) {
      const osc = audioContext.createOscillator();
      const gain = audioContext.createGain();
      osc.type = "square";
      osc.frequency.value = 220;
      gain.gain.setValueAtTime(0.15, start + offset);
      gain.gain.exponentialRampToValueAtTime(0.001, start + offset + 0.15);
      osc.connect(gain).connect(audioContext.destination);
      osc.start(start + offset);
      osc.stop(start + offset + 0.15);
    }
  }

  // Failures get the error tone followed by the spoken reason. Both follow the speaker toggle.
  function announceFailure(text: string) {
    if (!speakResults.value) {
      return;
    }
    playErrorTone();
    setTimeout(() => speak(text), ERROR_TONE_MS);
  }

  function spokenName(entry: ScanEntry): string {
    const name = entry.products[Math.max(entry.selected, 0)]?.item.name ?? "";
    return name.split(/\s+/).slice(0, SPOKEN_NAME_MAX_WORDS).join(" ");
  }

  function toggleSpeech() {
    speakResults.value = !speakResults.value;
    if (!speakResults.value && speechSupported) {
      window.speechSynthesis.cancel();
    }
  }
  let nextEntryId = 0;

  const selectedEntries = computed(() => entries.value.filter(e => e.selected >= 0 && e.products[e.selected]));
  const pending = computed(() => entries.value.some(e => e.status === "searching"));

  const locationsStore = useLocationStore();
  const tagStore = useTagStore();
  const tags = computed(() => tagStore.tags);
  const entityTypeStore = useEntityTypeStore();
  const itemTypes = computed(() => entityTypeStore.itemTypes);

  const location = ref<EntitySummary | null>(null);
  const entityTypeId = ref<string | null>(null);
  const tagIds = ref<string[]>([]);

  type BarcodeTableHeader = {
    text: string;
    value: string;
    align?: "left" | "center" | "right";
    type?: "name" | "url";
  };

  const defaultHeaders = [
    {
      text: "items.name",
      value: "name",
      align: "center",
      type: "name",
    },
    { text: "items.manufacturer", value: "manufacturer", align: "center" },
    { text: "items.model_number", value: "modelNumber", align: "center" },
    { text: "components.item.product_import.db_source", value: "search_engine_name", align: "center", type: "url" },
  ] satisfies BarcodeTableHeader[];

  // Need for later filtering
  const headers = defaultHeaders;

  onMounted(() => {
    const cleanup = registerOpenDialogCallback(DialogID.ProductImport, params => {
      errorMessage.value = null;
      importing.value = false;

      applyDestination(params?.locationId, params?.tagIds);
      if (!entityTypeId.value) {
        entityTypeId.value = itemTypes.value[0]?.id ?? null;
      }

      // Scanned entries persist across opens (e.g. bouncing to the camera scanner and back)
      // until they are imported or cleared.
      if (params?.barcode) {
        addBarcode(params.barcode);
      }

      focusBarcodeInput();
    });

    onUnmounted(cleanup);
  });

  const api = useUserApi();
  const route = useRoute();

  function routeId(segment: string): string | null {
    if (!route.fullPath.includes(`/${segment}/`)) {
      return null;
    }
    const id = route.params.id;
    return (Array.isArray(id) ? id[0] : id) ?? null;
  }

  // Location/tags come from, in order: the create dialog that opened us, the page we were opened on
  // (only when starting a fresh list, so a scan session isn't redirected mid-way), what was already
  // chosen here, and finally the first location.
  function applyDestination(locationId?: string, paramTagIds?: string[]) {
    const fresh = entries.value.length === 0;

    const locId = locationId ?? (fresh ? routeId("location") : null);
    const found = locId ? locationsStore.allLocations.find(l => l.id === locId) : undefined;
    if (found) {
      location.value = found;
    } else if (!location.value) {
      location.value = locationsStore.allLocations[0] ?? null;
    }

    if (paramTagIds) {
      tagIds.value = [...paramTagIds];
    } else if (fresh) {
      const tagId = routeId("tag");
      tagIds.value = tagId ? [tagId] : [];
    }
  }

  function focusBarcodeInput() {
    nextTick(() => {
      barcodeInputWrapper.value?.querySelector("input")?.focus();
    });
  }

  function submitBarcode() {
    if (addBarcode(barcode.value)) {
      barcode.value = "";
    }
    focusBarcodeInput();
  }

  function addBarcode(raw: string): boolean {
    errorMessage.value = null;
    const code = raw?.trim() ?? "";

    if (code.length === 0 || !/^[0-9]+$/.test(code)) {
      errorMessage.value = t("components.item.product_import.error_invalid_barcode");
      // Stay quiet on a stray Enter in an empty field; only an actual bad scan gets the error cue
      if (code.length > 0) {
        announceFailure(t("components.item.product_import.speech_invalid"));
      }
      return false;
    }

    // Scanning the same product again bumps its quantity instead of adding a duplicate row,
    // and moves it back to the top since the list is ordered most recent scan first
    const existing = entries.value.find(e => e.barcode === code);
    if (existing) {
      existing.quantity += 1;
      entries.value = [existing, ...entries.value.filter(e => e.id !== existing.id)];
      toast.info(t("components.item.product_import.quantity_increased", { barcode: code, count: existing.quantity }));
      if (existing.status === "found") {
        speak(
          t("components.item.product_import.speech_quantity", { name: spokenName(existing), count: existing.quantity })
        );
      }
      return true;
    }

    entries.value.unshift({
      id: nextEntryId++,
      barcode: code,
      quantity: 1,
      status: "searching",
      products: [],
      selected: -1,
    });
    // Look the entry up through the reactive array so status updates re-render
    lookup(entries.value[0]!);
    return true;
  }

  async function lookup(entry: ScanEntry) {
    entry.status = "searching";
    entry.error = undefined;

    try {
      const result = await api.products.searchFromBarcode(entry.barcode);
      if (result.error) {
        entry.status = "error";
        entry.error = t("errors.api_failure") + result.error;
      } else if (!Array.isArray(result.data) || result.data.length === 0) {
        // A 204 (no provider matched, or every provider failed) comes back from the client as {}, not []
        entry.status = "not_found";
        entry.products = [];
        entry.selected = -1;
      } else {
        entry.status = "found";
        entry.products = result.data;
        // Pre-select the first match so a scan-and-import run needs no clicking
        entry.selected = 0;
      }
    } catch (error) {
      entry.status = "error";
      entry.error = t("components.item.product_import.error_exception") + error;
      console.error(entry.error);
    }

    if (entry.status === "found") {
      speak(spokenName(entry));
    } else if (entry.status === "not_found") {
      announceFailure(t("components.item.product_import.speech_not_found"));
    } else {
      announceFailure(t("components.item.product_import.speech_failed"));
    }
  }

  function removeEntry(id: number) {
    entries.value = entries.value.filter(e => e.id !== id);
  }

  function clearEntries() {
    entries.value = [];
    errorMessage.value = null;
    focusBarcodeInput();
  }

  function openScanner() {
    openDialog(DialogID.Scanner);
  }

  function importSelected() {
    const selected = selectedEntries.value;
    if (selected.length === 0) {
      return;
    }

    if (selected.length === 1) {
      // A single product keeps the original flow: open the full create dialog for review
      const entry = selected[0]!;
      const p = entry.products[entry.selected]!;
      removeEntry(entry.id);
      openDialog(DialogID.CreateEntity, {
        params: {
          baseType: "item",
          product: p,
          locationId: location.value?.id,
          tagIds: [...tagIds.value],
        },
      });
      return;
    }

    bulkCreate(selected);
  }

  async function bulkCreate(selected: ScanEntry[]) {
    const locationId = location.value?.id;
    const typeId = entityTypeId.value;
    if (!locationId) {
      toast.error(t("components.entity.create_modal.toast.please_select_location"));
      return;
    }
    if (!typeId) {
      toast.error(t("components.entity.create_modal.toast.please_select_entity_type"));
      return;
    }

    importing.value = true;
    const created: number[] = [];

    // The list is newest first; create oldest first so items are added in scan order
    for (const entry of [...selected].reverse()) {
      const p = entry.products[entry.selected]!;
      const { error, data } = await api.items.create({
        parentId: locationId,
        locationId: null,
        name: p.item.name.slice(0, 255),
        quantity: Math.max(1, Math.floor(entry.quantity) || 1),
        description: (p.item.description ?? "").slice(0, 1000),
        manufacturer: (p.manufacturer ?? "").slice(0, 255),
        modelNumber: (p.modelNumber ?? "").slice(0, 255),
        tagIds: tagIds.value,
        entityTypeId: typeId,
      });

      if (error) {
        entry.status = "error";
        entry.error = t("components.item.product_import.import_failed");
        console.error(error);
        announceFailure(t("components.item.product_import.speech_import_failed", { name: spokenName(entry) }));
        continue;
      }

      created.push(entry.id);

      if (p.imageURL && p.imageBase64) {
        const { error: attachError } = await api.items.attachments.add(
          data.id,
          dataURLtoFile(p.imageBase64, "product_view.jpg"),
          "product_view.jpg",
          AttachmentTypes.Photo,
          true
        );
        if (attachError) {
          toast.error(t("components.entity.create_modal.toast.upload_failed", { photoName: p.item.name }));
          console.error(attachError);
        }
      }
    }

    entries.value = entries.value.filter(e => !created.includes(e.id));
    importing.value = false;

    if (created.length > 0) {
      toast.success(t("components.item.product_import.import_success", { count: created.length }));
    }

    // Failed rows stay in the list, marked with an error, so they can be retried
    if (created.length === selected.length) {
      closeDialog(DialogID.ProductImport);
      navigateTo(`/location/${locationId}`);
    }
  }

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  function extractValue(data: Record<string, any>, value: string) {
    const parts = value.split(".");
    let current = data;
    for (const part of parts) {
      current = current[part];
    }
    return current;
  }

  function cell(h: BarcodeTableHeader) {
    return `cell-${h.value.replace(".", "_")}`;
  }

  function selectProduct(entry: ScanEntry, index: number) {
    // Unselect if already selected, which skips this barcode on import
    entry.selected = entry.selected === index ? -1 : index;
  }
</script>

<style>
  tr.selected {
    background-color: hsl(var(--primary));
    color: hsl(var(--background));
  }

  tr:hover.selected {
    background-color: hsl(var(--primary));
  }
</style>
