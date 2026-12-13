# Рисунки для раздела 2.2: линейный, точечный, столбчатый график и гистограмма.
# Нужные пакеты: CairoMakie, CSV, DataFrames.

using CairoMakie, CSV, DataFrames, Dates, Statistics

CairoMakie.activate!(type = "pdf")
set_theme!(
    fontsize = 14.4,
    Axis = (
        xlabelcolor = :black, ylabelcolor = :black,
        xticklabelcolor = :black, yticklabelcolor = :black,
        xtickcolor = :black, ytickcolor = :black,
        spinewidth = 1, topspinevisible = true, rightspinevisible = true,
        xgridcolor = (:gray, 0.3), ygridcolor = (:gray, 0.3),
        xgridvisible = true, ygridvisible = true,
        backgroundcolor = :white,
    ),
)

DATA_FILE = joinpath(@__DIR__, "..", "data", "volgograd_2015_2024.csv")
OUT_DIR = joinpath(@__DIR__, "..", "figures")

# в файле первые три строки служебные, названия столбцов в 4-й
df = CSV.read(DATA_FILE, DataFrame; header = 4)
rename!(df, [:date, :temp, :hum, :prec])
df.date = Date.(df.date)
df.month = month.(df.date)
df.doy = dayofyear.(df.date)

mkpath(OUT_DIR)
sz = (440, 300)

months_short = ["янв", "фев", "мар", "апр", "май", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"]
mid_month = [16, 46, 75, 106, 136, 167, 197, 228, 259, 289, 320, 350]

# скользящее среднее
function movavg(v, k)
    n = length(v)
    h = k ÷ 2
    return [mean(v[max(1, i - h):min(n, i + h)]) for i in 1:n]
end

# линейный график
y23 = filter(r -> year(r.date) == 2023, df)
clim = sort(combine(groupby(df, :doy), :temp => mean => :temp), :doy)
clim_s = movavg(clim.temp, 7)
fig1 = Figure(size = sz)
ax1 = Axis(fig1[1, 1]; xlabel = "Месяц", ylabel = "Температура, °C", xticks = (mid_month, months_short), xticklabelrotation = pi / 4, xticklabelalign = (:right, :center))
lines!(ax1, y23.doy, y23.temp; color = (:dodgerblue3, 0.6), linewidth = 1.2, label = "2023 год")
lines!(ax1, clim.doy, clim_s; color = "#c1121f", linewidth = 3, label = "Среднее 2015–2024")
xlims!(ax1, 1, 366)
ylims!(ax1, -22, 38)
Legend(fig1[0, 1], ax1; orientation = :horizontal, framevisible = false, tellwidth = false)
save(joinpath(OUT_DIR, "lines.pdf"), fig1; pt_per_unit = 1)

# точечный график
fig2 = Figure(size = sz)
ax2 = Axis(fig2[1, 1]; xlabel = "Температура, °C", ylabel = "Влажность, %")
sc = scatter!(ax2, df.temp, df.hum; color = df.temp, colormap = :thermal, markersize = 4, alpha = 0.8)
Colorbar(fig2[1, 2], sc; label = "Температура, °C", width = 14)
save(joinpath(OUT_DIR, "scatter.pdf"), fig2; pt_per_unit = 1)

# столбчатая диаграмма
monthly = sort(combine(groupby(df, :month), :temp => mean => :temp), :month)
lim = maximum(abs, monthly.temp)
fig3 = Figure(size = sz)
ax3 = Axis(fig3[1, 1]; xlabel = "Месяц", ylabel = "Средняя температура, °C", xticks = (1:12, months_short), xticklabelrotation = pi / 4, xticklabelalign = (:right, :center))
bp = barplot!(ax3, monthly.month, monthly.temp; color = monthly.temp, colormap = :coolwarm, colorrange = (-lim, lim), strokecolor = :black, strokewidth = 1)
Colorbar(fig3[1, 2], bp; label = "°C", width = 14)
save(joinpath(OUT_DIR, "bars.pdf"), fig3; pt_per_unit = 1)

# гистограмма
tmean = round(mean(df.temp); digits = 1)
tmean_ru = replace(string(tmean), "." => ",")
fig4 = Figure(size = sz)
ax4 = Axis(fig4[1, 1]; xlabel = "Температура, °C", ylabel = "Число дней")
hist!(ax4, df.temp; bins = 30, color = "#4C78A8", strokecolor = :black, strokewidth = 0.7)
lines!(ax4, [tmean, tmean], [0, 262]; color = "#c1121f", linewidth = 3, linestyle = :dash)
text!(ax4, tmean + 1.5, 285; text = "Среднее: $(tmean_ru) °C", align = (:left, :center), color = :black)
xlims!(ax4, -27, 37)
ylims!(ax4, 0, 320)
save(joinpath(OUT_DIR, "hist.pdf"), fig4; pt_per_unit = 1)
