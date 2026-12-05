import { useI18n } from "vue-i18n";
import type { UserClient } from "~~/lib/api/user";
import type { StatsFormat } from "~~/components/global/StatCard/types";

type StatCard = {
  label: string;
  value: number;
  type: StatsFormat;
};

export function statCardData(api: UserClient) {
  const { t } = useI18n();

  const { data: statistics } = useAsyncData(
    "statistics",
    async () => {
      const { data } = await api.stats.group();
      return data;
    },
    {
      deep: true,
    }
  );

  return computed(() => {
    // Margin on sold items: (revenue - cost) / revenue. 0 when nothing has been sold.
    const soldPrice = statistics.value?.totalSoldPrice || 0;
    const soldCost = statistics.value?.totalSoldPurchasePrice || 0;
    const profitMargin = soldPrice > 0 ? ((soldPrice - soldCost) / soldPrice) * 100 : 0;

    return [
      {
        label: t("home.total_value"),
        value: statistics.value?.totalItemPrice || 0,
        type: "currency",
      },
      {
        label: t("home.total_items"),
        value: statistics.value?.totalItems || 0,
        type: "number",
      },
      {
        label: t("home.total_locations"),
        value: statistics.value?.totalLocations || 0,
        type: "number",
      },
      {
        label: t("home.total_tags"),
        value: statistics.value?.totalTags || 0,
        type: "number",
      },
      {
        label: t("home.profit_margin"),
        value: profitMargin,
        type: "percent",
      },
    ] as StatCard[];
  });
}
