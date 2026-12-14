
import UIKit

final class WeatherViewController: UIViewController {

    private let viewModel: WeatherViewModel

    // MARK: - UI
    private let gradientLayer = CAGradientLayer()
    private let searchBar = UISearchBar()
    private let controlsStack = UIStackView()
    private var locationButton = UIButton()
    private var unitsButton = UIButton()
    private var favoritesButton = UIButton()
    private let starButton = UIButton(type: .system)

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let cityLabel = UILabel()
    private let iconView = UIImageView()
    private let tempLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let feelsValueLabel = UILabel()
    private let humidityValueLabel = UILabel()
    private let windValueLabel = UILabel()

    private let hourlyScroll = UIScrollView()
    private let hourStack = UIStackView()
    private let dailyStack = UIStackView()

    private let spinner = UIActivityIndicatorView(style: .large)
    private let errorLabel = UILabel()
    private let errorStack = UIStackView()

    private static let dayColors: [CGColor] = [
        UIColor(red: 0.13, green: 0.35, blue: 0.82, alpha: 1).cgColor,
        UIColor(red: 0.42, green: 0.68, blue: 0.97, alpha: 1).cgColor
    ]
    private static let nightColors: [CGColor] = [
        UIColor(red: 0.04, green: 0.06, blue: 0.20, alpha: 1).cgColor,
        UIColor(red: 0.22, green: 0.17, blue: 0.44, alpha: 1).cgColor
    ]

    // MARK: - Init
    init(viewModel: WeatherViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) не используется — интерфейс только кодом")
    }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        setupGradient()
        setupSearchBar()
        setupControls()
        setupContent()
        setupOverlays()
        setupConstraints()

        viewModel.onStateChange = { [weak self] state in
            self?.render(state)
        }
        viewModel.search(query: "Москва")
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        gradientLayer.frame = view.bounds
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    // MARK: - Setup

    private func setupGradient() {
        gradientLayer.colors = Self.dayColors
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        gradientLayer.frame = view.bounds
        view.layer.insertSublayer(gradientLayer, at: 0)
    }

    private func setupSearchBar() {
        searchBar.delegate = self
        searchBar.searchBarStyle = .minimal
        searchBar.searchTextField.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        searchBar.searchTextField.textColor = .white
        searchBar.searchTextField.attributedPlaceholder = NSAttributedString(
            string: "Город, например Казань",
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.6)]
        )
        searchBar.searchTextField.leftView?.tintColor = .white
        searchBar.tintColor = .white
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)
    }

    private func makeControlButton(title: String? = nil, symbol: String? = nil) -> UIButton {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.image = symbol.flatMap { UIImage(systemName: $0) }
        config.imagePadding = 6
        config.baseBackgroundColor = UIColor.white.withAlphaComponent(0.15)
        config.baseForegroundColor = .white
        config.cornerStyle = .large
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        let button = UIButton(configuration: config)
        button.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }

    private func setupControls() {
        locationButton = makeControlButton(title: "Рядом", symbol: "location.fill")
        locationButton.addTarget(self, action: #selector(locationTapped), for: .touchUpInside)

        unitsButton = makeControlButton(title: viewModel.unit.symbol)
        unitsButton.addTarget(self, action: #selector(unitsTapped), for: .touchUpInside)

        favoritesButton = makeControlButton(symbol: "list.bullet")
        favoritesButton.addTarget(self, action: #selector(favoritesTapped), for: .touchUpInside)

        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        controlsStack.axis = .horizontal
        controlsStack.spacing = 8
        controlsStack.translatesAutoresizingMaskIntoConstraints = false
        [locationButton, spacer, unitsButton, favoritesButton].forEach {
            controlsStack.addArrangedSubview($0)
        }
        view.addSubview(controlsStack)
    }

    private func setupContent() {
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = false
        scrollView.isHidden = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 20
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        contentStack.addArrangedSubview(makeHeader())
        contentStack.addArrangedSubview(makeHourlyCard())
        contentStack.addArrangedSubview(makeDailyCard())
    }

    private func makeHeader() -> UIStackView {
        cityLabel.font = .systemFont(ofSize: 24, weight: .semibold)
        cityLabel.textColor = .white
        cityLabel.textAlignment = .center
        cityLabel.numberOfLines = 2

        starButton.addTarget(self, action: #selector(starTapped), for: .touchUpInside)
        updateStarButton()

        let cityRow = UIStackView(arrangedSubviews: [cityLabel, starButton])
        cityRow.axis = .horizontal
        cityRow.spacing = 8
        cityRow.alignment = .center

        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 64, weight: .light)

        tempLabel.font = .systemFont(ofSize: 88, weight: .thin)
        tempLabel.textColor = .white
        tempLabel.textAlignment = .center

        descriptionLabel.font = .systemFont(ofSize: 18, weight: .medium)
        descriptionLabel.textColor = UIColor.white.withAlphaComponent(0.9)
        descriptionLabel.textAlignment = .center

        let metrics = UIStackView(arrangedSubviews: [
            makeMetric(title: "Ощущается", valueLabel: feelsValueLabel),
            makeMetric(title: "Влажность", valueLabel: humidityValueLabel),
            makeMetric(title: "Ветер", valueLabel: windValueLabel)
        ])
        metrics.axis = .horizontal
        metrics.distribution = .fillEqually
        metrics.spacing = 8

        let header = UIStackView(arrangedSubviews: [cityRow, iconView, tempLabel, descriptionLabel, metrics])
        header.axis = .vertical
        header.alignment = .center
        header.spacing = 8
        header.setCustomSpacing(16, after: descriptionLabel)

        iconView.heightAnchor.constraint(equalToConstant: 80).isActive = true
        metrics.widthAnchor.constraint(equalTo: header.widthAnchor).isActive = true
        cityRow.widthAnchor.constraint(lessThanOrEqualTo: header.widthAnchor).isActive = true
        return header
    }

    private func makeMetric(title: String, valueLabel: UILabel) -> UIStackView {
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12)
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.7)
        titleLabel.textAlignment = .center

        valueLabel.text = "—"
        valueLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.numberOfLines = 2

        let stack = UIStackView(arrangedSubviews: [titleLabel, valueLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.alignment = .center
        return stack
    }

    private func makeCard() -> UIView {
        let view = UIView()
        view.backgroundColor = UIColor.white.withAlphaComponent(0.14)
        view.layer.cornerRadius = 20
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }

    private func makeSectionTitle(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 14, weight: .semibold)
        label.textColor = UIColor.white.withAlphaComponent(0.8)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    private func makeHourlyCard() -> UIView {
        let card = makeCard()
        let title = makeSectionTitle("Почасовой прогноз")

        hourlyScroll.showsHorizontalScrollIndicator = false
        hourlyScroll.translatesAutoresizingMaskIntoConstraints = false

        hourStack.axis = .horizontal
        hourStack.spacing = 8
        hourStack.translatesAutoresizingMaskIntoConstraints = false
        hourlyScroll.addSubview(hourStack)

        card.addSubview(title)
        card.addSubview(hourlyScroll)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),

            hourlyScroll.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 12),
            hourlyScroll.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
            hourlyScroll.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            hourlyScroll.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            hourlyScroll.heightAnchor.constraint(equalToConstant: 88),

            hourStack.topAnchor.constraint(equalTo: hourlyScroll.contentLayoutGuide.topAnchor),
            hourStack.bottomAnchor.constraint(equalTo: hourlyScroll.contentLayoutGuide.bottomAnchor),
            hourStack.leadingAnchor.constraint(equalTo: hourlyScroll.contentLayoutGuide.leadingAnchor, constant: 8),
            hourStack.trailingAnchor.constraint(equalTo: hourlyScroll.contentLayoutGuide.trailingAnchor, constant: -8),
            hourStack.heightAnchor.constraint(equalTo: hourlyScroll.frameLayoutGuide.heightAnchor)
        ])
        return card
    }

    private func makeDailyCard() -> UIView {
        let card = makeCard()
        let title = makeSectionTitle("Прогноз на 7 дней")

        dailyStack.axis = .vertical
        dailyStack.spacing = 12
        dailyStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(title)
        card.addSubview(dailyStack)

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),

            dailyStack.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 12),
            dailyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            dailyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            dailyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])
        return card
    }

    private func setupOverlays() {
        spinner.hidesWhenStopped = true
        spinner.color = .white
        spinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(spinner)

        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        errorLabel.textColor = .white
        errorLabel.font = .systemFont(ofSize: 15)

        var config = UIButton.Configuration.filled()
        config.title = "Повторить"
        config.baseBackgroundColor = UIColor.white.withAlphaComponent(0.2)
        config.baseForegroundColor = .white
        config.cornerStyle = .large
        let retryButton = UIButton(configuration: config)
        retryButton.addTarget(self, action: #selector(retryTapped), for: .touchUpInside)

        errorStack.axis = .vertical
        errorStack.spacing = 16
        errorStack.alignment = .center
        errorStack.isHidden = true
        errorStack.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        errorStack.layer.cornerRadius = 16
        errorStack.isLayoutMarginsRelativeArrangement = true
        errorStack.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        errorStack.addArrangedSubview(errorLabel)
        errorStack.addArrangedSubview(retryButton)
        errorStack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(errorStack)
    }

    private func setupConstraints() {
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            controlsStack.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 8),
            controlsStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            controlsStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: controlsStack.bottomAnchor, constant: 4),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -32),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            errorStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            errorStack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            errorStack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            errorStack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32)
        ])
    }

    // MARK: - Рендер состояния

    private func render(_ state: WeatherViewModel.State) {
        switch state {
        case .idle:
            break
        case .loading:
            errorStack.isHidden = true
            spinner.startAnimating()
        case .loaded:
            spinner.stopAnimating()
            scrollView.isHidden = false
            errorStack.isHidden = true
            showLoaded()
        case .error(let message):
            spinner.stopAnimating()
            errorLabel.text = message
            errorStack.isHidden = false
        }
    }

    private func showLoaded() {
        guard let current = viewModel.current else { return }
        cityLabel.text = current.cityName
        tempLabel.text = current.temperature
        descriptionLabel.text = current.description
        iconView.image = UIImage(systemName: current.iconName)
        feelsValueLabel.text = current.feelsLike
        humidityValueLabel.text = current.humidity
        windValueLabel.text = current.wind
        gradientLayer.colors = current.isDay ? Self.dayColors : Self.nightColors
        updateUnitsButton()
        updateStarButton()

        hourStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        viewModel.hourly.forEach { hourStack.addArrangedSubview(makeHourItem($0)) }

        dailyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, item) in viewModel.daily.enumerated() {
            dailyStack.addArrangedSubview(makeDailyRow(item))
            if i < viewModel.daily.count - 1 {
                let separator = UIView()
                separator.backgroundColor = UIColor.white.withAlphaComponent(0.12)
                separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
                dailyStack.addArrangedSubview(separator)
            }
        }
    }

    private func updateUnitsButton() {
        unitsButton.configuration?.title = viewModel.unit.symbol
    }

    private func updateStarButton() {
        let symbol = viewModel.isFavorite ? "star.fill" : "star"
        let config = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        starButton.setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
        starButton.tintColor = viewModel.isFavorite ? .systemYellow : UIColor.white.withAlphaComponent(0.7)
    }

    private func makeHourItem(_ item: HourlyItem) -> UIStackView {
        let time = UILabel()
        time.text = item.time
        time.font = .systemFont(ofSize: 12)
        time.textColor = UIColor.white.withAlphaComponent(0.75)
        time.textAlignment = .center

        let icon = UIImageView(image: UIImage(systemName: item.iconName))
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)

        let temp = UILabel()
        temp.text = item.temperature
        temp.font = .systemFont(ofSize: 15, weight: .semibold)
        temp.textColor = .white
        temp.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [time, icon, temp])
        stack.axis = .vertical
        stack.distribution = .fillEqually
        stack.alignment = .center
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: 56).isActive = true
        return stack
    }

    private func makeDailyRow(_ item: DailyForecastItem) -> UIStackView {
        let day = UILabel()
        day.text = item.weekday
        day.font = .systemFont(ofSize: 16, weight: .medium)
        day.textColor = .white
        day.widthAnchor.constraint(equalToConstant: 84).isActive = true

        let icon = UIImageView(image: UIImage(systemName: item.iconName))
        icon.tintColor = .white
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 18)
        icon.widthAnchor.constraint(equalToConstant: 28).isActive = true

        let spacer = UIView()

        let min = UILabel()
        min.text = item.minTemp
        min.font = .systemFont(ofSize: 16)
        min.textColor = UIColor.white.withAlphaComponent(0.65)
        min.textAlignment = .right
        min.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let max = UILabel()
        max.text = item.maxTemp
        max.font = .systemFont(ofSize: 16, weight: .semibold)
        max.textColor = .white
        max.textAlignment = .right
        max.widthAnchor.constraint(equalToConstant: 44).isActive = true

        let row = UIStackView(arrangedSubviews: [day, icon, spacer, min, max])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        return row
    }

    // MARK: - Действия

    @objc private func locationTapped() { viewModel.loadCurrentLocation() }
    @objc private func unitsTapped() { viewModel.toggleUnits(); updateUnitsButton() }
    @objc private func starTapped() { viewModel.toggleFavorite() }
    @objc private func retryTapped() { viewModel.retry() }

    @objc private func favoritesTapped() {
        let favoritesVC = FavoritesViewController(viewModel: viewModel)
        favoritesVC.onSelect = { [weak self] city in
            self?.viewModel.load(city: city)
        }
        present(UINavigationController(rootViewController: favoritesVC), animated: true)
    }
}

// MARK: - UISearchBarDelegate

extension WeatherViewController: UISearchBarDelegate {
    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        viewModel.search(query: searchBar.text ?? "")
    }
}
