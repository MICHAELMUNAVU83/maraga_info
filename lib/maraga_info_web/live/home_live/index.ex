defmodule MaragaInfoWeb.HomeLive.Index do
  use MaragaInfoWeb, :live_view

  alias MaragaInfo.Content
  alias MaragaInfo.Content.MediaItem
  alias MaragaInfo.Content.Post
  alias MaragaInfo.Volunteers
  alias MaragaInfo.Volunteers.WelcomeNotifier
  alias MaragaInfo.VoterDrive
  alias MaragaInfo.VoterDrive.Registration
  alias MaragaInfoWeb.Seo

  @social_links [
    %{name: "x", href: "https://x.com/dkmaraga", label: "X"},
    %{name: "instagram", href: "https://www.instagram.com/maraga2027", label: "Instagram"},
    %{name: "youtube", href: "https://www.youtube.com/@dkmaraga", label: "YouTube"}
  ]

  @volunteer_interests [
    "Fund Raising / Donating",
    "Civic Education",
    "Community Organization",
    "Issue Based Organizing",
    "Digital Organizing",
    "Volunteer Recruitment & Training"
  ]

  @fallback_videos [
    %{
      title: "Maraga Arrested at Nairobi Protest",
      thumb: "/images/maxresdefault.jpg",
      href: "https://www.youtube.com/watch?v=o0KmjcGd6jw"
    },
    %{
      title: "Ukombozi Campaign Launch — Turkana",
      thumb: "/images/gallery/1.jpg",
      href: "https://www.youtube.com/@dkmaraga"
    },
    %{
      title: "On the Campaign Trail",
      thumb: "/images/gallery/2.jpg",
      href: "https://www.youtube.com/@dkmaraga"
    },
    %{
      title: "Justice for Every County",
      thumb: "/images/gallery/3.jpg",
      href: "https://www.youtube.com/@dkmaraga"
    },
    %{
      title: "Meet David Maraga",
      thumb: "/images/gallery/4.jpg",
      href: "https://www.youtube.com/@dkmaraga"
    },
    %{
      title: "Rallying for 2027",
      thumb: "/images/gallery/5.jpg",
      href: "https://www.youtube.com/@dkmaraga"
    }
  ]

  # Layout classes for the 5-tile gallery collage, applied in order to the
  # media items fetched from the database.
  @gallery_layout [
    %{class: "col-span-2 row-span-2", height_class: "h-64 sm:h-full"},
    %{class: "", height_class: "h-44 sm:h-full"},
    %{class: "", height_class: "h-44 sm:h-full"},
    %{class: "", height_class: "h-44 sm:h-full"},
    %{class: "object-center", height_class: "h-44  sm:h-full"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    news_items = Content.list_published_posts(scope: :posts, limit: 6)
    gallery_images = build_gallery_images()
    videos = build_campaign_videos()
    events = Content.list_upcoming_events(limit: 3)
    featured_event = List.first(events)

    content = Content.list_settings_map("home.")
    stats = build_stats(content)

    # Auto-dismiss the upcoming-event popup after 10 minutes; the visitor can
    # also close it sooner with the X button.
    if connected?(socket) and featured_event do
      Process.send_after(self(), :close_event_modal, :timer.minutes(10))
    end

    {:ok,
     assign(socket,
       featured_event: featured_event,
       show_event_modal: featured_event != nil,
       page_title: Seo.default_title(),
       page_description: Seo.default_description(),
       canonical_url: Seo.site_url(),
       structured_data: Seo.home_structured_data(news_items),
       social_links: @social_links,
       news_items: news_items,
       stats: stats,
       videos: videos,
       events: events,
       gallery_images: gallery_images,
       selected_gallery_image: nil,
       subscribed: false,
       subscribe_error: nil,
       show_subscribe_modal: false,
       volunteer_form: to_form(VoterDrive.change_registration(%Registration{}), as: :volunteer),
       volunteer_submitted: false,
       volunteer_interests: @volunteer_interests,
       donate_amount: 500,
       content: content
     )}
  end

  @impl true
  def handle_event("select_donate_amount", %{"amount" => amount}, socket) do
    {:noreply, assign(socket, :donate_amount, parse_amount(amount))}
  end

  def handle_event("custom_donate_amount", %{"amount" => amount}, socket) do
    {:noreply, assign(socket, :donate_amount, parse_amount(amount))}
  end

  def handle_event("close_event_modal", _params, socket) do
    {:noreply, assign(socket, :show_event_modal, false)}
  end

  def handle_event("open_gallery_image", %{"id" => id}, socket) do
    selected = Enum.find(socket.assigns.gallery_images, &(to_string(&1.id) == id))

    {:noreply, assign(socket, :selected_gallery_image, selected)}
  end

  def handle_event("close_gallery_image", _params, socket) do
    {:noreply, assign(socket, :selected_gallery_image, nil)}
  end

  def handle_event("subscribe_email", params, socket) do
    case Volunteers.create_volunteer(%{
           email: params["email"],
           full_name: params["full_name"],
           phone: params["phone"],
           county: params["county"],
           additional_info: "Newsletter subscriber (website)"
         }) do
      {:ok, volunteer} ->
        WelcomeNotifier.deliver_welcome_email(volunteer.email)

        {:noreply,
         assign(socket, subscribed: true, subscribe_error: nil, show_subscribe_modal: true)}

      {:error, changeset} ->
        # An already-registered email is still a "success" for the visitor.
        if already_subscribed?(changeset) do
          {:noreply,
           assign(socket, subscribed: true, subscribe_error: nil, show_subscribe_modal: true)}
        else
          {:noreply,
           assign(socket,
             subscribed: false,
             subscribe_error: "Please enter a valid email address."
           )}
        end
    end
  end

  def handle_event("close_subscribe_modal", _params, socket) do
    {:noreply, assign(socket, :show_subscribe_modal, false)}
  end

  def handle_event("validate_volunteer", %{"volunteer" => params}, socket) do
    changeset =
      %Registration{}
      |> VoterDrive.change_registration(params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :volunteer_form, to_form(changeset, as: :volunteer))}
  end

  def handle_event("register_volunteer", %{"volunteer" => params}, socket) do
    case VoterDrive.create_registration(params) do
      {:ok, _registration} ->
        {:noreply,
         assign(socket,
           volunteer_form:
             to_form(VoterDrive.change_registration(%Registration{}), as: :volunteer),
           volunteer_submitted: true
         )}

      {:error, changeset} ->
        {:noreply, assign(socket, :volunteer_form, to_form(changeset))}
    end
  end

  def handle_event("new_volunteer", _params, socket) do
    {:noreply,
     assign(socket,
       volunteer_form: to_form(VoterDrive.change_registration(%Registration{}), as: :volunteer),
       volunteer_submitted: false
     )}
  end

  # Kenya's 47 counties, so subscriber locations stay consistent instead of
  # arriving as free text.
  defp kenyan_counties do
    [
      "Baringo",
      "Bomet",
      "Bungoma",
      "Busia",
      "Elgeyo-Marakwet",
      "Embu",
      "Garissa",
      "Homa Bay",
      "Isiolo",
      "Kajiado",
      "Kakamega",
      "Kericho",
      "Kiambu",
      "Kilifi",
      "Kirinyaga",
      "Kisii",
      "Kisumu",
      "Kitui",
      "Kwale",
      "Laikipia",
      "Lamu",
      "Machakos",
      "Makueni",
      "Mandera",
      "Marsabit",
      "Meru",
      "Migori",
      "Mombasa",
      "Murang'a",
      "Nairobi",
      "Nakuru",
      "Nandi",
      "Narok",
      "Nyamira",
      "Nyandarua",
      "Nyeri",
      "Samburu",
      "Siaya",
      "Taita-Taveta",
      "Tana River",
      "Tharaka-Nithi",
      "Trans Nzoia",
      "Turkana",
      "Uasin Gishu",
      "Vihiga",
      "Wajir",
      "West Pokot"
    ]
  end

  defp already_subscribed?(%Ecto.Changeset{errors: errors}) do
    Enum.any?(errors, fn
      {:email, {_message, opts}} -> Keyword.get(opts, :constraint) == :unique
      _ -> false
    end)
  end

  @impl true
  def handle_info(:close_event_modal, socket) do
    {:noreply, assign(socket, :show_event_modal, false)}
  end

  defp build_campaign_videos do
    case Content.list_published_media_items(media_type: "video") do
      [] ->
        Enum.map(@fallback_videos, &Map.put(&1, :href, "/media/videos"))

      items ->
        Enum.map(items, fn item ->
          %{
            title: item.title,
            thumb: item.image_url || "/images/gallery/1.jpg",
            href: "/media/videos"
          }
        end)
    end
  end

  defp build_gallery_images do
    Content.list_landing_media_items()
    |> Enum.take(length(@gallery_layout))
    |> Enum.zip(@gallery_layout)
    |> Enum.map(fn {item, layout} ->
      layout
      |> Map.put(:id, item.id)
      |> Map.put(:image, item.image_url)
      |> Map.put(:title, item.title)
      |> Map.put(:category, item.category)
      |> Map.put(:description, item.description)
      |> Map.put(:image_position, MediaItem.image_position_style(item))
    end)
  end

  defp build_stats(content) do
    [
      %{
        value: get_content(content, "home.stats.stat1_value", "1,250"),
        label: get_content(content, "home.stats.stat1_label", "Judgments"),
        description:
          get_content(
            content,
            "home.stats.stat1_description",
            "Decisions that shaped Kenya's law"
          )
      },
      %{
        value: get_content(content, "home.stats.stat2_value", "#1"),
        label: get_content(content, "home.stats.stat2_label", "In Africa"),
        description:
          get_content(
            content,
            "home.stats.stat2_description",
            "Annulled a presidential election"
          ),
        badge: get_content(content, "home.stats.stat2_badge", "Historic First")
      },
      %{
        value: get_content(content, "home.stats.stat3_value", "47"),
        label: get_content(content, "home.stats.stat3_label", "Counties"),
        description:
          get_content(
            content,
            "home.stats.stat3_description",
            "Justice delivered to every corner"
          )
      },
      %{
        value: get_content(content, "home.stats.stat4_value", "0"),
        label: get_content(content, "home.stats.stat4_label", "Tolerance"),
        description:
          get_content(content, "home.stats.stat4_description", "For corruption & impunity")
      }
    ]
  end

  # Returns the setting value, falling back to the default when the key is
  # absent or the stored value is an empty string.
  defp get_content(content, key, default) do
    case Map.get(content, key) do
      nil -> default
      "" -> default
      value -> value
    end
  end

  # Section visibility, toggled from the admin Home Page screen. Only an
  # explicit "false" hides a section, so sections with no setting row yet stay
  # visible.
  defp section_visible?(content, section) do
    Map.get(content, "home.#{section}.visible") != "false"
  end

  @default_hero_image "/images/IMG_2075.jpg"

  # Hero images are stored as a JSON-encoded list under "home.hero.bg_images".
  # Falls back to the legacy single "home.hero.bg_image" setting, then to the
  # default photo, so older content keeps working after this migration.
  defp hero_images(content) do
    case Map.get(content, "home.hero.bg_images") do
      json when is_binary(json) and json != "" ->
        case Jason.decode(json) do
          {:ok, [_ | _] = images} ->
            Enum.map(images, &normalize_hero_image/1)

          _ ->
            [
              normalize_hero_image(
                get_content(content, "home.hero.bg_image", @default_hero_image)
              )
            ]
        end

      _ ->
        [normalize_hero_image(get_content(content, "home.hero.bg_image", @default_hero_image))]
    end
  end

  defp normalize_hero_image(url) when is_binary(url), do: %{url: url, x: 50, y: 30}

  defp normalize_hero_image(%{"url" => url} = image),
    do: %{url: url, x: image["x"] || 50, y: image["y"] || 30}

  defp hero_interval_ms(content) do
    seconds =
      case Integer.parse(get_content(content, "home.hero.interval_seconds", "6")) do
        {value, _} when value > 0 -> value
        _ -> 6
      end

    seconds * 1000
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id="top" class="min-h-screen bg-white">
      <.upcoming_event_modal :if={@show_event_modal && @featured_event} event={@featured_event} />
      <.subscribe_success_modal :if={@show_subscribe_modal} />
      <.site_header />
      <.hero_section :if={section_visible?(@content, :hero)} content={@content} />
      <.donate_section
        :if={section_visible?(@content, :mission)}
        content={@content}
        donate_amount={@donate_amount}
      />
      <.events_section :if={section_visible?(@content, :events)} events={@events} content={@content} />
      <.news_section
        :if={section_visible?(@content, :news)}
        news_items={@news_items}
        content={@content}
      />
      <.newsletter_section
        :if={section_visible?(@content, :newsletter) or section_visible?(@content, :stats)}
        stats={@stats}
        content={@content}
        subscribed={@subscribed}
        subscribe_error={@subscribe_error}
      />
      <%!-- <.shop_section shop_items={@shop_items} /> --%>
      <.agenda_section :if={section_visible?(@content, :agenda)} videos={@videos} content={@content} />
      <.gallery_section gallery_images={@gallery_images} />
      <.volunteer_section
        form={@volunteer_form}
        submitted={@volunteer_submitted}
        interests={@volunteer_interests}
      />
      <.site_footer id="footer" />

      <.modal
        :if={@selected_gallery_image}
        id="home-gallery-lightbox"
        show
        on_cancel={JS.push("close_gallery_image")}
      >
        <img
          src={@selected_gallery_image.image}
          alt={@selected_gallery_image.title}
          class="max-h-[70vh] w-full rounded-[6px] object-contain"
        />
        <div class="mt-5">
          <span class="font-head text-xs uppercase tracking-[0.18em] text-crimson">
            {@selected_gallery_image.category}
          </span>
          <h3 class="mt-1 font-head text-2xl uppercase tracking-[0.04em] text-blueink">
            {@selected_gallery_image.title}
          </h3>
          <p
            :if={present?(@selected_gallery_image.description)}
            class="mt-3 text-base leading-7 text-grayink"
          >
            {@selected_gallery_image.description}
          </p>
          <a
            href={@selected_gallery_image.image}
            target="_blank"
            rel="noopener"
            class="mt-5 inline-flex items-center gap-2 font-head text-xs font-semibold uppercase tracking-[0.16em] text-crimson transition hover:text-blueink"
          >
            Open full size <.icon name="hero-arrow-top-right-on-square-mini" class="h-4 w-4" />
          </a>
        </div>
      </.modal>
    </div>
    """
  end

  attr :form, Phoenix.HTML.Form, required: true
  attr :submitted, :boolean, default: false
  attr :interests, :list, required: true

  defp volunteer_section(assigns) do
    assigns = assign(assigns, :counties, kenyan_counties())

    ~H"""
    <section id="volunteer" class="bg-blueink px-4 py-16 sm:px-6 lg:py-24">
      <div class="mx-auto max-w-6xl overflow-hidden rounded-[10px] bg-ghost shadow-2xl">
        <div class="border-b border-blueink/10 px-6 py-10 text-center sm:px-10 lg:px-16">
          <p class="font-head text-xs font-semibold uppercase tracking-[0.24em] text-crimson">
            Join the movement
          </p>
          <h2 class="mt-3 font-head text-4xl uppercase leading-none text-blueink sm:text-5xl">
            Volunteer for Kenya
          </h2>
          <p class="mx-auto mt-4 max-w-3xl text-base leading-7 text-grayink sm:text-lg">
            Add your voice, skills and time to a people-powered campaign working to reset,
            restore and rebuild our country.
          </p>
        </div>

        <div :if={@submitted} id="volunteer-success" class="px-6 py-16 text-center sm:px-10">
          <div class="mx-auto flex h-16 w-16 items-center justify-center rounded-full bg-crimson text-white">
            <.icon name="hero-check" class="h-9 w-9" />
          </div>
          <h3 class="mt-6 font-head text-3xl uppercase text-blueink">
            Thank you for stepping forward
          </h3>
          <p class="mx-auto mt-3 max-w-xl text-grayink">
            Your details have been received. Our campaign team will be in touch with ways to get involved.
          </p>
          <button
            type="button"
            phx-click="new_volunteer"
            class="mt-8 rounded-[5px] bg-crimson px-7 py-3 font-head text-xs font-semibold uppercase tracking-[0.15em] text-white"
          >
            Add another volunteer
          </button>
        </div>

        <.form
          :let={f}
          for={@form}
          id="volunteer-form"
          phx-change="validate_volunteer"
          phx-submit="register_volunteer"
          class={if @submitted, do: "hidden", else: "px-6 py-10 sm:px-10 lg:px-16"}
        >
          <.form_section title="Personal information" icon="hero-user">
            <div class="grid gap-5 md:grid-cols-2">
              <.input field={f[:first_name]} label="First name" required />
              <.input field={f[:last_name]} label="Last name" required />
              <.input field={f[:phone]} type="tel" label="Phone number" required />
              <.input field={f[:email]} type="email" label="Email address" required />
            </div>
          </.form_section>

          <.form_section title="Location information" icon="hero-map-pin">
            <div class="grid gap-5 md:grid-cols-2">
              <.input
                field={f[:county]}
                type="select"
                label="County"
                prompt="Select county"
                options={@counties}
                required
              />
              <.input field={f[:constituency]} label="Constituency" required />
              <.input field={f[:ward]} label="Ward" required />
              <.input field={f[:polling_station]} label="Polling station (optional)" />
            </div>
          </.form_section>

          <.form_section title="How would you like to help?" icon="hero-hand-raised">
            <div class="grid gap-3 md:grid-cols-2">
              <label
                :for={interest <- @interests}
                class="flex cursor-pointer items-center gap-3 rounded-[6px] border border-blueink/15 bg-white px-4 py-4 text-sm font-semibold text-blueink transition hover:border-crimson"
              >
                <input
                  type="checkbox"
                  name="volunteer[interests][]"
                  value={interest}
                  checked={interest in (f[:interests].value || [])}
                  class="h-5 w-5 rounded border-blueink/30 text-crimson focus:ring-crimson"
                />
                {interest}
              </label>
            </div>
            <p
              :for={error <- Enum.map(f[:interests].errors, &translate_error/1)}
              class="mt-2 text-sm text-crimson"
            >
              {error}
            </p>
          </.form_section>

          <.form_section title="Additional information" icon="hero-chat-bubble-left-right">
            <.input
              field={f[:additional_info]}
              type="textarea"
              label="Tell us about your skills, experience or how you would like to contribute (optional)"
              rows="5"
            />
          </.form_section>

          <div class="flex justify-end border-t border-blueink/10 pt-7">
            <button
              type="submit"
              class="w-full rounded-[5px] bg-crimson px-8 py-4 font-head text-sm font-semibold uppercase tracking-[0.16em] text-white transition hover:bg-blueink sm:w-auto"
            >
              Join the movement
            </button>
          </div>
        </.form>
      </div>
    </section>
    """
  end

  attr :title, :string, required: true
  attr :icon, :string, required: true
  slot :inner_block, required: true

  defp form_section(assigns) do
    ~H"""
    <fieldset class="mb-9">
      <legend class="mb-5 flex w-full items-center gap-3 border-b border-blueink/10 pb-3 font-head text-xl uppercase text-blueink">
        <.icon name={@icon} class="h-6 w-6 text-crimson" />
        {@title}
      </legend>
      {render_slot(@inner_block)}
    </fieldset>
    """
  end

  attr :content, :map, default: %{}

  defp hero_section(assigns) do
    bg_images = hero_images(assigns.content)

    assigns =
      assign(assigns,
        bg_images: bg_images,
        hero_interval_ms: hero_interval_ms(assigns.content),
        title: get_content(assigns.content, "home.hero.title", "David Kenani Maraga -  2027"),
        tagline:
          get_content(assigns.content, "home.hero.tagline", "Reset. Restore. Rebuild Kenya."),
        cta1_label: get_content(assigns.content, "home.hero.cta1_label", "Read More"),
        cta1_href: get_content(assigns.content, "home.hero.cta1_href", "#mission"),
        cta2_label:
          get_content(assigns.content, "home.hero.cta2_label", "Jiandikishe Kupiga Kura"),
        cta2_href:
          get_content(
            assigns.content,
            "home.hero.cta2_href",
            "#volunteer"
          )
      )

    ~H"""
    <section id="hero" class="relative overflow-hidden">
      <div
        :if={length(@bg_images) > 1}
        id="hero-slider"
        phx-hook="HeroSlider"
        data-interval={@hero_interval_ms}
        aria-hidden="true"
        class="absolute inset-0"
      >
        <div
          :for={{image, index} <- Enum.with_index(@bg_images)}
          class={["hero-slide", index == 0 && "is-active"]}
          style={"background-position: #{image.x}% #{image.y}%; background-image: url('#{image.url}');"}
        >
        </div>
      </div>

      <div
        :if={length(@bg_images) <= 1}
        aria-hidden="true"
        class="absolute inset-0 bg-cover"
        style={"background-position: #{List.first(@bg_images).x}% #{List.first(@bg_images).y}%; background-image: url('#{List.first(@bg_images).url}');"}
      >
      </div>

      <%!-- Keeps the hero copy legible while the curtains are open. --%>
      <div
        aria-hidden="true"
        class="absolute inset-0 bg-gradient-to-b from-black/60 via-black/55 to-black/70"
      >
      </div>

      <div aria-hidden="true" class="absolute inset-0">
        <div class="hero-color-slide hero-color-slide-left" data-hero-curtain></div>
        <div class="hero-color-slide hero-color-slide-right" data-hero-curtain></div>
      </div>

      <div class="relative z-10 mx-auto flex min-h-screen w-full max-w-container items-center px-4 lg:px-6">
        <div class="w-full text-center">
          <h3 class="font-head text-[32px] font-semibold uppercase leading-[1.05] tracking-[3px] text-white md:text-[48px] lg:text-[60px]">
            {@title}
          </h3>
          <h1 class="mt-3 font-serifi text-2xl italic text-white sm:text-3xl md:text-4xl lg:text-5xl">
            {@tagline}
          </h1>

          <div class="mt-8 flex flex-col items-stretch gap-4 sm:flex-row sm:items-center sm:gap-0">
            <div class="flex sm:w-1/2 sm:justify-end sm:pr-3">
              <a
                href={@cta1_href}
                class="inline-flex w-full min-w-[190px] items-center justify-center rounded-full bg-white px-8 py-3.5 font-head text-[13px] font-bold uppercase tracking-[0.2em] text-blueink transition duration-300 hover:bg-crimson sm:w-auto"
              >
                {@cta1_label}
              </a>
            </div>
            <div class="flex sm:w-1/2 sm:justify-start sm:pl-3">
              <a
                href={@cta2_href}
                rel={if external_url?(@cta2_href), do: "noopener", else: nil}
                target={if external_url?(@cta2_href), do: "_blank", else: nil}
                class="inline-flex w-full min-w-[190px] items-center justify-center rounded-full border-2 border-white px-8 py-3.5 font-head text-[13px] font-bold uppercase tracking-[0.2em] text-white transition duration-300 hover:bg-white hover:text-blueink sm:w-auto"
              >
                {@cta2_label}
              </a>
            </div>
          </div>
        </div>
      </div>
    </section>
    """
  end

  defp external_url?(href) when is_binary(href),
    do: String.starts_with?(href, ["http://", "https://"])

  defp external_url?(_href), do: false

  attr :content, :map, default: %{}
  attr :donate_amount, :integer, default: nil

  defp donate_section(assigns) do
    assigns =
      assign(assigns,
        donate_url:
          get_content(
            assigns.content,
            "home.donate.button_url",
            "https://donations.davidmaraga.com/"
          ),
        amounts: [50, 100, 200, 500, 1000, 2500],
        selected:
          assigns.donate_amount in [50, 100, 200, 500, 1000, 2500] && assigns.donate_amount
      )

    ~H"""
    <section id="donate" class="bg-[#f7f3ea] px-4 py-20 sm:px-[30px] lg:py-[140px]">
      <div class="mx-auto grid max-w-container gap-6 lg:grid-cols-[1fr_520px]">
        <div class="relative flex min-h-[520px] flex-col justify-end overflow-hidden rounded-[10px] p-8 text-white sm:p-[50px]">
          <img
            src="/images/gallery/3.jpg"
            alt="Supporters at a Maraga rally"
            loading="lazy"
            class="absolute inset-0 h-full w-full object-cover object-top"
          />
          <div class="absolute inset-0 bg-gradient-to-t from-ink via-ink/75 to-ink/10"></div>
          <div class="relative">
            <p class="font-head text-sm font-semibold uppercase tracking-[0.12em] text-brand">
              . Donate
            </p>
            <h2 class="mt-5 max-w-[520px] font-head text-4xl uppercase leading-tight md:text-5xl">
              Fuel a people-powered campaign
            </h2>
            <p class="mt-5 max-w-[480px] text-lg leading-[1.7] text-white/85">
              This movement is funded by ordinary Kenyans, not powerful interests. Every shilling helps us reset, restore and rebuild Kenya.
            </p>
            <ul class="mt-8 grid gap-3 text-base sm:grid-cols-2">
              <li
                :for={
                  item <- [
                    "Outreach across all 47 counties",
                    "Voter registration drives",
                    "Town halls & rallies",
                    "Official, secure donation site"
                  ]
                }
                class="flex items-center gap-3"
              >
                <.icon name="hero-check" class="h-5 w-5 shrink-0 text-brand" />{item}
              </li>
            </ul>
          </div>
        </div>

        <div class="flex flex-col gap-8 rounded-[10px] bg-white p-8 shadow-[0_30px_60px_-30px_rgba(50,103,59,0.35)] sm:p-[40px]">
          <div class="flex items-center justify-between gap-4">
            <div>
              <p class="font-head text-[13px] font-semibold uppercase tracking-[0.12em] text-grayink">
                Support the campaign
              </p>
              <h3 class="mt-3 font-head text-2xl uppercase text-ink">Choose your contribution</h3>
            </div>
            <span class="flex h-14 w-14 shrink-0 items-center justify-center overflow-hidden rounded-full ring-2 ring-[#e6e6e6]">
              <img
                src="/images/correct badge with correct colors.png"
                alt=""
                class="h-full w-full scale-[1.6] object-cover"
              />
            </span>
          </div>

          <div class="grid grid-cols-2 gap-3 sm:grid-cols-3">
            <button
              :for={amount <- @amounts}
              type="button"
              phx-click="select_donate_amount"
              phx-value-amount={amount}
              class={[
                "rounded-[10px] border px-4 py-4 text-center font-head text-lg font-semibold uppercase tracking-[0.04em] transition",
                if(@selected == amount,
                  do: "border-blueink bg-blueink text-white",
                  else: "border-[#e6e6e6] bg-white text-ink hover:border-ink"
                )
              ]}
            >
              KES {format_kes(amount)}
            </button>
          </div>

          <form phx-change="custom_donate_amount" onsubmit="return false" class="flex flex-col gap-2">
            <span class="font-head text-[13px] font-semibold uppercase tracking-[0.12em] text-grayink">
              Or enter another amount
            </span>
            <span class="flex items-center rounded-[10px] border border-[#e6e6e6] px-4 focus-within:border-ink">
              <span class="font-head font-semibold text-grayink">KES</span>
              <input
                id="don-other"
                name="amount"
                type="number"
                min="10"
                step="10"
                inputmode="numeric"
                placeholder="e.g. 750"
                value={if(@selected, do: "", else: @donate_amount)}
                phx-debounce="200"
                class="w-full border-0 bg-transparent px-3 py-4 text-lg text-ink outline-none focus:ring-0"
              />
            </span>
          </form>

          <div class="flex flex-col gap-4 border-t border-[#e6e6e6] pt-8">
            <p class="text-base text-ink/80">
              You are giving
              <strong class="font-head text-xl text-ink">
                {if @donate_amount,
                  do: "KES #{format_kes(@donate_amount)}",
                  else: "an amount of your choice"}
              </strong>
            </p>
            <a
              href={donate_amount_url(@donate_url, @donate_amount && to_string(@donate_amount))}
              class="flex w-full items-center justify-between rounded-[10px] bg-red-500 px-6 py-4 font-head text-lg font-semibold uppercase tracking-[0.04em] text-white transition hover:bg-red-600"
            >
              Donate now
              <span class="flex h-9 w-9 items-center justify-center rounded-full bg-white/20">
                <.icon name="hero-arrow-right" class="h-5 w-5" />
              </span>
            </a>
            <p class="flex items-center gap-2 text-sm text-grayink">
              <.icon name="hero-lock-closed" class="h-4 w-4 shrink-0" />
              You’ll complete your gift securely on donations.davidmaraga.com
            </p>
          </div>
        </div>
      </div>
    </section>
    """
  end

  defp parse_amount(value) do
    case Integer.parse(to_string(value)) do
      {n, _} when n > 0 -> n
      _ -> nil
    end
  end

  defp format_kes(n) do
    n
    |> Integer.to_string()
    |> String.reverse()
    |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
    |> String.reverse()
  end

  attr :news_items, :list, required: true
  attr :content, :map, default: %{}

  defp news_section(assigns) do
    assigns =
      assign(assigns,
        title_prefix: get_content(assigns.content, "home.news.title_prefix", "latest"),
        title_accent: get_content(assigns.content, "home.news.title_accent", "News"),
        description:
          get_content(
            assigns.content,
            "home.news.description",
            "Get the latest updates on the campaign trail, policy positions, and more."
          )
      )

    ~H"""
    <section
      id="news"
      phx-hook="RevealOnScroll"
      class="reveal-on-scroll bg-ghost pb-20 pt-12 md:py-20"
    >
      <div class="mx-auto max-w-container px-4">
        <.section_heading
          title={"#{@title_prefix} #{@title_accent}"}
          accent={@title_accent}
          description={@description}
        />

        <div
          :if={Enum.empty?(@news_items)}
          class="rounded-[8px] bg-white px-8 py-12 text-center shadow-[0_15px_40px_rgba(15,30,80,0.08)]"
        >
          <h3 class="font-head text-2xl uppercase tracking-[0.08em] text-blueink">
            No blogs published yet
          </h3>
          <p class="mx-auto mt-3 max-w-2xl text-base leading-7 text-grayink">
            Log into the admin area, create your first post, and it will appear here automatically.
          </p>
        </div>

        <div :if={not Enum.empty?(@news_items)} class="grid grid-cols-1 gap-7 md:grid-cols-3">
          <.news_card :for={item <- @news_items} item={item} />
        </div>
      </div>
    </section>
    """
  end

  attr :stats, :list, required: true
  attr :content, :map, default: %{}
  attr :subscribed, :boolean, default: false
  attr :subscribe_error, :string, default: nil

  defp newsletter_section(assigns) do
    assigns =
      assign(assigns,
        counties: kenyan_counties(),
        subscribe_field_class:
          "w-full rounded-[5px] border border-white/30 bg-white/95 px-5 py-[18px] text-base text-blueink outline-none placeholder:text-grayink focus:border-crimson",
        bg_image:
          get_content(
            assigns.content,
            "home.newsletter.bg_image",
            "/images/maraga-town.jpg"
          ),
        eyebrow: get_content(assigns.content, "home.newsletter.eyebrow", "Stay in the loop"),
        heading:
          get_content(assigns.content, "home.newsletter.heading", "Subscribe to Our Emails"),
        description:
          get_content(
            assigns.content,
            "home.newsletter.description",
            "Get campaign updates, rally announcements, and policy highlights delivered straight to your inbox."
          ),
        stats_eyebrow: get_content(assigns.content, "home.stats.eyebrow", "Kenya 2027"),
        stats_heading: get_content(assigns.content, "home.stats.heading", "David Maraga"),
        stats_tagline:
          get_content(
            assigns.content,
            "home.stats.tagline",
            "For President · Integrity · Justice · Nation"
          ),
        stats_motto: get_content(assigns.content, "home.stats.motto", "Ukatiba Ndio Tiba"),
        show_newsletter: section_visible?(assigns.content, :newsletter),
        show_stats: section_visible?(assigns.content, :stats)
      )

    ~H"""
    <section id="newsletter">
      <div
        :if={@show_newsletter}
        class="relative bg-cover bg-center"
        style={"background-image: url('#{@bg_image}');"}
      >
        <div class="absolute inset-0 bg-black/60"></div>

        <div
          id="newsletter-callout"
          phx-hook="RevealOnScroll"
          class="reveal-on-scroll relative z-10 mx-auto flex max-w-container flex-col items-center px-4 py-28 text-center"
        >
          <svg
            class="mb-5 h-12 w-12 text-white"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="1.5"
            stroke-linecap="round"
            stroke-linejoin="round"
            aria-hidden="true"
          >
            <rect x="3" y="5" width="18" height="14" rx="2" />
            <path d="m3 7 9 6 9-6" />
          </svg>

          <h3 class="font-serifi text-2xl italic text-white">{@eyebrow}</h3>
          <h2 class="mt-2 font-head text-4xl uppercase tracking-[.5px] text-white md:text-5xl">
            {@heading}
          </h2>
          <p class="mt-5 max-w-2xl text-base leading-7 text-white/80 sm:text-lg">
            {@description}
          </p>

          <div :if={@subscribed} class="mt-8 flex items-center gap-2 text-lg text-white">
            <svg
              class="h-6 w-6 text-white"
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              stroke-width="2"
              stroke-linecap="round"
              stroke-linejoin="round"
              aria-hidden="true"
            >
              <path d="M20 6 9 17l-5-5" />
            </svg>
            Thanks! You're on the list — we'll be in touch.
          </div>

          <form
            :if={!@subscribed}
            phx-submit="subscribe_email"
            class="mt-8 w-full max-w-2xl text-left"
          >
            <div class="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <label class="block">
                <span class="sr-only">Full name</span>
                <input
                  type="text"
                  name="full_name"
                  autocomplete="name"
                  placeholder="Full name"
                  class={@subscribe_field_class}
                />
              </label>
              <label class="block">
                <span class="sr-only">Email address</span>
                <input
                  type="email"
                  name="email"
                  required
                  autocomplete="email"
                  placeholder="Email address (required)"
                  class={@subscribe_field_class}
                />
              </label>
              <label class="block">
                <span class="sr-only">Phone number</span>
                <input
                  type="tel"
                  name="phone"
                  autocomplete="tel"
                  placeholder="Phone number"
                  class={@subscribe_field_class}
                />
              </label>
              <label class="block">
                <span class="sr-only">County</span>
                <select name="county" class={@subscribe_field_class}>
                  <option value="">Select your county</option>
                  <option :for={county <- @counties} value={county}>{county}</option>
                </select>
              </label>
            </div>

            <button
              type="submit"
              class="mt-3 inline-flex w-full items-center justify-center gap-2 rounded-[5px] bg-crimson px-[30px] py-[18px] font-head text-[15px] font-semibold uppercase tracking-wide text-white transition hover:bg-blueink sm:w-auto"
            >
              Subscribe
              <svg
                class="h-4 w-4"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                stroke-width="2"
                stroke-linecap="round"
                stroke-linejoin="round"
                aria-hidden="true"
              >
                <line x1="5" y1="12" x2="19" y2="12" />
                <polyline points="12 5 19 12 12 19" />
              </svg>
            </button>
          </form>

          <p :if={@subscribe_error} class="mt-3 text-sm text-white">
            {@subscribe_error}
          </p>
        </div>
      </div>

      <div :if={@show_stats} class="bg-[#0b7600] py-20 text-white">
        <div class="mx-auto max-w-[1040px] px-4">
          <div class="text-center">
            <div class="mx-auto h-2 w-full max-w-[620px] overflow-hidden rounded-full bg-[#d61f26]">
              <div class="grid h-full grid-cols-4">
                <span class="bg-[#d61f26]"></span>
                <span class="bg-black"></span>
                <span class="bg-white"></span>
                <span class="bg-[#d61f26]"></span>
              </div>
            </div>

            <p class="mt-10 font-head text-sm uppercase tracking-[0.45em] text-[#d0b216] sm:text-base">
              {@stats_eyebrow}
            </p>
            <h2 class="mt-4 font-head text-4xl font-bold uppercase tracking-[0.06em] text-white sm:text-5xl md:text-6xl">
              {@stats_heading}
            </h2>
            <p class="mt-4 font-head text-sm uppercase tracking-[0.45em] text-white/70 sm:text-base">
              {@stats_tagline}
            </p>
            <div class="mx-auto mt-8 h-1 w-24 rounded-full bg-[#d0b216]"></div>
          </div>

          <div class="mx-auto mt-14 grid w-[100%] grid-cols-1 gap-8 md:grid-cols-2 xl:grid-cols-4">
            <.stat_card :for={stat <- @stats} stat={stat} />
          </div>

          <p class="mt-14 text-center font-head text-2xl uppercase tracking-[0.28em] text-white/72 sm:text-3xl md:text-4xl">
            {@stats_motto}
          </p>
        </div>
      </div>
    </section>
    """
  end

  attr :events, :list, required: true
  attr :content, :map, default: %{}

  defp events_section(assigns) do
    assigns =
      assign(assigns,
        events_title_prefix: get_content(assigns.content, "home.events.title_prefix", "Upcoming"),
        events_title_accent: get_content(assigns.content, "home.events.title_accent", "Events"),
        events_description:
          get_content(
            assigns.content,
            "home.events.description",
            "Follow the latest news and updates from the campaign trail ."
          )
      )

    ~H"""
    <section id="events" class="bg-ghost py-20">
      <div class="mx-auto max-w-container px-4">
        <.section_heading
          title={"#{@events_title_prefix} #{@events_title_accent}"}
          accent={@events_title_accent}
          description={@events_description}
        />

        <div :if={@events != []} class="grid grid-cols-1 gap-7 md:grid-cols-3">
          <.event_card :for={event <- @events} event={event} />
        </div>

        <p :if={@events == []} class="text-center text-base leading-7 text-grayink">
          No upcoming events scheduled yet — check the calendar for updates.
        </p>

        <div class="mt-10 text-center">
          <.link
            navigate={~p"/events"}
            class="inline-flex items-center justify-center rounded-full bg-blueink px-8 py-3.5 font-head text-[13px] font-bold uppercase tracking-[0.2em] text-white transition duration-300 hover:bg-crimson"
          >
            View Full Calendar
          </.link>
        </div>
      </div>
    </section>
    """
  end

  attr :videos, :list, required: true
  attr :content, :map, default: %{}

  defp agenda_section(assigns) do
    assigns =
      assign(assigns,
        videos_description:
          get_content(
            assigns.content,
            "home.agenda.description",
            "Catch the latest from the trail"
          )
      )

    ~H"""
    <section id="agenda" class="bg-white py-20">
      <div class="mx-auto max-w-container px-4">
        <p class="mx-auto mb-12 max-w-xl text-center text-base leading-7 text-grayink">
          {@videos_description}
        </p>
      </div>

      <.video_carousel videos={@videos} />
    </section>
    """
  end

  attr :gallery_images, :list, required: true

  defp gallery_section(assigns) do
    ~H"""
    <section id="gallery" phx-hook="RevealOnScroll" class="reveal-on-scroll bg-white pb-20">
      <div class="mx-auto max-w-container px-4">
        <div class="grid h-auto grid-cols-2 gap-0 sm:h-[600px] sm:grid-cols-4 sm:grid-rows-2">
          <.gallery_item :for={image <- @gallery_images} image={image} />
        </div>
      </div>
    </section>
    """
  end

  attr :title, :string, required: true
  attr :accent, :string, required: true
  attr :description, :string, required: true

  defp section_heading(assigns) do
    base_title = String.trim_trailing(assigns.title, assigns.accent)

    assigns =
      assigns
      |> assign(:base_title, String.trim(base_title))

    ~H"""
    <div class="mb-12 text-center">
      <h2 class="font-head text-4xl uppercase text-blueink md:text-5xl">
        {@base_title} <span class="text-crimson">{@accent}</span>
      </h2>
      <p class="mx-auto mt-2 max-w-xl text-base leading-7 text-grayink">{@description}</p>
    </div>
    """
  end

  attr :item, :map, required: true

  defp news_card(assigns) do
    ~H"""
    <article class="group flex flex-col overflow-hidden rounded-[5px] bg-white shadow-[0_15px_40px_rgba(15,30,80,0.08)]">
      <.post_card_preview item={@item} />

      <div class="flex flex-1 flex-col p-7">
        <div class="flex items-center gap-2 text-xs">
          <span class="font-bold uppercase tracking-[2px] text-crimson">
            {format_post_date(@item.published_at)}
          </span>
          <span class="text-grayink">|</span>
          <.link
            navigate={~p"/blog/#{@item.slug}"}
            class="font-bold uppercase tracking-[1px] text-grayink transition hover:text-crimson"
          >
            {@item.category}
          </.link>
        </div>
        <.link navigate={~p"/blog/#{@item.slug}"}>
          <h4 class="mt-3 font-head text-2xl uppercase tracking-[.5px] text-blueink transition hover:text-crimson">
            {@item.title}
          </h4>
        </.link>
        <div class="my-5 h-px w-full bg-[#e6e6e6]"></div>
        <p class="mt-0 text-base leading-7 text-grayink">
          {Post.summary(@item)}
        </p>
      </div>
    </article>
    """
  end

  attr :event, :map, required: true

  defp upcoming_event_modal(assigns) do
    ~H"""
    <div
      id="upcoming-event-modal"
      class="fixed inset-0 z-[100] flex items-center justify-center px-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="upcoming-event-title"
    >
      <div
        class="absolute inset-0 bg-black/60 backdrop-blur-sm"
        phx-click="close_event_modal"
        aria-hidden="true"
      >
      </div>

      <div class="relative w-full max-w-lg overflow-hidden rounded-[14px] bg-white shadow-2xl">
        <button
          type="button"
          phx-click="close_event_modal"
          class="absolute right-3 top-3 z-10 flex h-9 w-9 items-center justify-center rounded-full bg-white/90 text-blueink shadow-md transition hover:bg-crimson hover:text-white"
          aria-label="Close"
        >
          <svg class="h-5 w-5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path stroke-linecap="round" stroke-linejoin="round" d="M6 6l12 12M18 6L6 18" />
          </svg>
        </button>

        <img
          :if={@event.image_url}
          src={@event.image_url}
          alt={@event.title}
          class="h-64 w-full bg-zinc-100 object-contain sm:h-80"
        />

        <div class="p-6 sm:p-8">
          <p class="font-head text-sm font-bold uppercase tracking-[0.2em] text-crimson">
            Upcoming Event
          </p>

          <h3
            id="upcoming-event-title"
            class="mt-3 font-head text-3xl uppercase leading-tight tracking-[0.5px] text-blueink"
          >
            {@event.title}
          </h3>

          <div class="mt-4 flex items-center gap-3 text-grayink">
            <div class="flex shrink-0 flex-col items-center justify-center rounded-[5px] bg-blueink px-4 py-2 text-white">
              <span class="font-head text-2xl leading-none">
                {Calendar.strftime(@event.starts_at, "%d")}
              </span>
              <span class="font-head text-xs uppercase tracking-wide">
                {Calendar.strftime(@event.starts_at, "%b")}
              </span>
            </div>
            <div class="text-base leading-6">
              <p>{Calendar.strftime(@event.starts_at, "%A, %d %B %Y")}</p>
              <p :if={!@event.all_day}>{Calendar.strftime(@event.starts_at, "%-I:%M %p")}</p>
              <p :if={@event.location} class="text-grayink/80">{@event.location}</p>
            </div>
          </div>

          <p :if={@event.description} class="mt-4 line-clamp-3 text-base leading-7 text-grayink">
            {@event.description}
          </p>

          <.link
            navigate={~p"/events/#{@event.id}"}
            class="mt-6 inline-flex w-full items-center justify-center rounded-full bg-crimson px-8 py-3 font-head text-[13px] font-bold uppercase tracking-[0.2em] text-white transition hover:bg-blueink"
          >
            View Event
          </.link>
        </div>
      </div>
    </div>
    """
  end

  defp subscribe_success_modal(assigns) do
    ~H"""
    <div
      id="subscribe-success-modal"
      class="fixed inset-0 z-[100] flex items-center justify-center px-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="subscribe-success-title"
    >
      <div
        class="absolute inset-0 bg-black/60 backdrop-blur-sm"
        phx-click="close_subscribe_modal"
        aria-hidden="true"
      >
      </div>

      <div class="relative w-full max-w-md overflow-hidden rounded-[14px] bg-white p-8 text-center shadow-2xl sm:p-10">
        <button
          type="button"
          phx-click="close_subscribe_modal"
          class="absolute right-3 top-3 z-10 flex h-9 w-9 items-center justify-center rounded-full bg-ghost text-blueink shadow-md transition hover:bg-crimson hover:text-white"
          aria-label="Close"
        >
          <svg class="h-5 w-5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path stroke-linecap="round" stroke-linejoin="round" d="M6 6l12 12M18 6L6 18" />
          </svg>
        </button>

        <div class="mx-auto flex h-16 w-16 items-center justify-center rounded-full bg-[#0b7600]/10">
          <svg
            class="h-9 w-9 text-[#0b7600]"
            viewBox="0 0 24 24"
            fill="none"
            stroke="currentColor"
            stroke-width="2.5"
            stroke-linecap="round"
            stroke-linejoin="round"
            aria-hidden="true"
          >
            <path d="M20 6 9 17l-5-5" />
          </svg>
        </div>

        <h3
          id="subscribe-success-title"
          class="mt-5 font-head text-2xl uppercase tracking-[0.5px] text-blueink"
        >
          You're In!
        </h3>

        <p class="mt-3 text-base leading-7 text-grayink">
          Thanks for joining the movement. Keep an eye on your inbox for campaign updates, events, and ways to get involved.
        </p>

        <button
          type="button"
          phx-click="close_subscribe_modal"
          class="mt-6 inline-flex w-full items-center justify-center rounded-full bg-crimson px-8 py-3 font-head text-[13px] font-bold uppercase tracking-[0.2em] text-white transition hover:bg-blueink"
        >
          Continue
        </button>
      </div>
    </div>
    """
  end

  attr :event, :map, required: true

  defp event_card(assigns) do
    ~H"""
    <article class="group flex flex-col gap-4">
      <.link
        :if={@event.image_url}
        navigate={~p"/events/#{@event.id}"}
        class="block overflow-hidden rounded-[10px] bg-zinc-100"
      >
        <img
          src={@event.image_url}
          alt={@event.title}
          class="h-64 w-full object-contain sm:h-72"
          loading="lazy"
        />
      </.link>

      <div class="flex items-stretch gap-4">
        <div class="flex shrink-0 flex-col items-center justify-center rounded-[5px] bg-blueink px-4 py-3 text-white">
          <div class="font-head text-3xl leading-none">
            {Calendar.strftime(@event.starts_at, "%d")}
          </div>
          <div class="font-head text-sm uppercase tracking-wide">
            {Calendar.strftime(@event.starts_at, "%b")}
          </div>
        </div>

        <div class="flex-1">
          <.link navigate={~p"/events/#{@event.id}"}>
            <h4 class="mt-0 font-head text-2xl uppercase tracking-[.5px] text-blueink transition hover:text-crimson">
              {@event.title}
            </h4>
          </.link>
          <p :if={@event.location} class="mt-1 text-base leading-7 text-grayink">
            {@event.location}
          </p>
        </div>
      </div>
    </article>
    """
  end

  attr :videos, :list, required: true

  defp video_carousel(assigns) do
    ~H"""
    <div class="video-marquee-wrap relative overflow-hidden">
      <div class="pointer-events-none absolute inset-y-0 left-0 z-10 w-12 bg-gradient-to-r from-white to-transparent sm:w-24">
      </div>
      <div class="pointer-events-none absolute inset-y-0 right-0 z-10 w-12 bg-gradient-to-l from-white to-transparent sm:w-24">
      </div>

      <div class="video-marquee flex w-max gap-6 px-3">
        <.video_card :for={video <- @videos ++ @videos} video={video} />
      </div>
    </div>
    """
  end

  attr :video, :map, required: true

  defp video_card(assigns) do
    ~H"""
    <.link
      navigate={@video.href}
      class="group relative block h-[220px] w-[320px] shrink-0 overflow-hidden rounded-[10px] bg-black shadow-[0_10px_30px_#0006] sm:h-[260px] sm:w-[420px]"
    >
      <img
        src={@video.thumb}
        alt=""
        loading="lazy"
        class="absolute inset-0 h-full w-full scale-110 object-cover object-center transition duration-500 group-hover:scale-[1.15] sm:scale-100 sm:group-hover:scale-105"
      />
      <div class="absolute inset-0 bg-black/50 transition group-hover:bg-black/35"></div>
      <div class="absolute inset-0 flex items-center justify-center">
        <span class="flex h-16 w-16 items-center justify-center rounded-full bg-white shadow-lg transition group-hover:scale-110">
          <svg
            class="ml-1 h-7 w-7 text-crimson"
            viewBox="0 0 24 24"
            fill="currentColor"
            aria-hidden="true"
          >
            <polygon points="6 4 20 12 6 20 6 4" />
          </svg>
        </span>
      </div>
      <div class="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/80 to-transparent p-4">
        <p class="font-head text-sm uppercase tracking-[0.1em] text-white">{@video.title}</p>
      </div>
    </.link>
    """
  end

  attr :stat, :map, required: true

  defp stat_card(assigns) do
    ~H"""
    <article class="relative rounded-[10px] border-2 border-[#b89e10] px-6 py-10 text-center shadow-[0_0_0_1px_rgba(255,255,255,0.03)] sm:px-8">
      <span
        :if={Map.get(@stat, :badge)}
        class="absolute left-1/2 top-0 -translate-x-1/2 -translate-y-1/2 rounded-[4px] bg-[#d0b216] px-4 py-1 font-head text-sm font-bold uppercase tracking-[0.2em] text-[#0b7600]"
      >
        {Map.get(@stat, :badge)}
      </span>

      <div class="font-head text-5xl font-bold leading-none text-white sm:text-6xl">
        {@stat.value}
      </div>
      <div class="mt-4 font-head text-2xl font-semibold uppercase tracking-wide text-[#d0b216]">
        {@stat.label}
      </div>
      <p class="mt-4 font-head text-base uppercase tracking-[0.18em] text-white/75 sm:text-lg">
        {@stat.description}
      </p>
    </article>
    """
  end

  attr :image, :map, required: true

  defp gallery_item(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="open_gallery_image"
      phx-value-id={@image.id}
      class={["group relative block overflow-hidden text-left", @image.class]}
      aria-label={"Open #{@image.title}"}
    >
      <img
        src={@image.image}
        alt={@image.title}
        loading="lazy"
        class={[
          @image.height_class,
          "w-full object-cover transition duration-500 group-hover:scale-105"
        ]}
        style={@image.image_position}
      />
      <span class="absolute inset-0 flex items-center justify-center bg-blueink/0 text-4xl font-light text-white opacity-0 transition group-hover:bg-blueink/60 group-hover:opacity-100 sm:text-5xl">
        +
      </span>
    </button>
    """
  end

  attr :label, :string, required: true
  attr :amount, :string, default: nil
  attr :donate_url, :string, required: true

  defp donation_chip(assigns) do
    ~H"""
    <a
      href={donate_amount_url(@donate_url, @amount)}
      class="block rounded-[5px] border border-[#e6e6e6] bg-white px-5 py-3 font-head font-medium text-blueink transition hover:border-crimson hover:bg-crimson hover:text-white"
    >
      {@label}
    </a>
    """
  end

  # Each preset amount opens the donations form with that value pre-filled;
  # "Other" (a nil amount) just opens the form.
  defp donate_amount_url(donate_url, nil), do: donate_url

  defp donate_amount_url(donate_url, amount) do
    uri = URI.parse(donate_url)

    query =
      (uri.query || "")
      |> URI.decode_query()
      |> Map.put("amount", amount)
      |> URI.encode_query()

    URI.to_string(%{uri | query: query})
  end

  defp format_post_date(nil), do: "Draft"

  defp format_post_date(%DateTime{} = published_at),
    do: Calendar.strftime(published_at, "%b %-d, %Y")

  defp present?(nil), do: false
  defp present?(value) when is_binary(value), do: String.trim(value) != ""
end
