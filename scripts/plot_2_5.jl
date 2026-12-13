# Рисунок 2.5: линейный график и гистограмма на одной фигуре.
# Нужные пакеты: CairoMakie, CSV, DataFrames.

using CairoMakie
using CSV
using DataFrames
using Statistics
using Dates

# данные

DATA_FILE = joinpath(@__DIR__, "..", "data", "volgograd_2015_2024.csv")
OUT_DIR = joinpath(@__DIR__, "..", "figures")

df = CSV.read(DATA_FILE, DataFrame, header=4)

# переименовываем столбцы
rename!(df,
    :time => :date,
    Symbol("temperature_2m_mean (°C)") => :temperature
)

# даты
df.date = Date.(string.(df.date))

df.year = year.(df.date)
df.dayofyear = dayofyear.(df.date)

# данные за 2023 год
df_2023 = filter(row -> row.year == 2023, df)
sort!(df_2023, :date)

# средняя температура по дням года
grouped = combine(
    groupby(df, :dayofyear),
    :temperature => mean => :temp_mean
)

sort!(grouped, :dayofyear)

# скользящее среднее
function moving_average(v, window=7)
    n = length(v)
    result = similar(v)
    half = window ÷ 2

    for i in 1:n
        from = max(1, i - half)
        to = min(n, i + half)
        result[i] = mean(v[from:to])
    end

    return result
end

grouped.temp_smooth = moving_average(grouped.temp_mean, 7)

# фигура

fig = Figure(size=(1200, 750), fontsize=14)

Label(fig[0, 1:2],
    "Температура воздуха в Волгограде (2015–2024)",
    fontsize=18,
    font=:bold
)

# верхний график

ax1 = Axis(fig[1, 1],
    xlabel="День года",
    ylabel="Температура, °C"
)

line1 = lines!(ax1,
    df_2023.dayofyear,
    df_2023.temperature,
    color=:steelblue,
    linewidth=1.5
)

line2 = lines!(ax1,
    grouped.dayofyear,
    grouped.temp_smooth,
    color=:crimson,
    linewidth=2
)

# легенда
Legend(fig[1, 2],
    [line1, line2],
    ["2023 год", "Средняя 2015–2024"],
    framevisible=true
)

# нижний график (гистограмма)

ax2 = Axis(fig[2, 1],
    xlabel="Температура, °C",
    ylabel="Число суток"
)

hist_plot = hist!(ax2,
    df.temperature,
    bins=40,
    color=(:steelblue, 0.7),
    strokewidth=0.5,
    strokecolor=:gray
)

# средняя температура
mean_temp = mean(df.temperature)

mean_line = vlines!(ax2,
    [mean_temp],
    color=:black,
    linestyle=:dash,
    linewidth=1.5
)

# легенда
Legend(fig[2, 2],
    [hist_plot, mean_line],
    ["Распределение температуры",
     "Среднее = $(round(mean_temp, digits=1)) °C"],
    framevisible=true
)

# отступы между графиками

rowgap!(fig.layout, 25)
colgap!(fig.layout, 20)

# сохраняем

mkpath(OUT_DIR)
save(joinpath(OUT_DIR, "figure_2_5.pdf"), fig)

display(fig)

println("Рисунок сохранён в figure_2_5.pdf")
